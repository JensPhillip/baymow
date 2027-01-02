"""omlaeg.py <model> <ud> [--fp32] : Plapre 4 nano -> de fem ONNX-filer og to json-filer, sherpa-onnx 1.13.8 forventer.
Stemmerne (gemte KV-tilstande) bygges ind i lm_main og vælges af referencelydens første prøve: 0 = Freja, 1 = Søren."""
import os, sys, json, math, warnings
os.environ["HF_HUB_OFFLINE"] = "1"; warnings.filterwarnings("ignore")
model, out = sys.argv[1:3]; sys.path.append(model); os.makedirs(out, exist_ok=True)
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F
from safetensors.torch import load_file
from plapre4 import Plapre4
torch.set_grad_enabled(False)
tts = Plapre4(model, int8=False, threads=4); M = tts.model; lm, mimi = M.flow_lm, M.mimi
H, D, NL = 16, 64, 6

class DQ(torch.autograd.Function):
    @staticmethod
    def forward(ctx, x, w, s, z): return x @ (w.float() * s)
    @staticmethod
    def symbolic(g, x, w, s, z):
        o = g.op("com.microsoft::DynamicQuantizeMatMul", x, w, s, z); t = x.type(); n = t.sizes()
        return o.setType(t.with_sizes(list(n[:-1]) + [w.type().sizes()[1]]) if n else t)
class QLinear(nn.Module):
    def __init__(self, lin, q):
        super().__init__(); w = lin.weight.detach().T.clone(); self.q = q
        if q:
            s = w.abs().amax(0) / 127.0
            self.register_buffer("w", torch.round(w / s).clamp(-127, 127).to(torch.int8)); self.register_buffer("s", s); self.register_buffer("z", torch.zeros_like(s, dtype=torch.int8))
        else: self.register_buffer("w", w)
    def forward(self, x): return DQ.apply(x, self.w, self.s, self.z) if self.q else x @ self.w

def rope(x, pos):                       # x [1,T,H,D], pos [T]
    f = torch.exp(torch.arange(D // 2, dtype=torch.float32) * (-math.log(10000.0) * 2 / D)); a = pos.float().view(1, -1, 1, 1) * f
    r, i = x[..., 0::2], x[..., 1::2]; c, s = torch.cos(a), torch.sin(a)
    return torch.stack([r * c - i * s, r * s + i * c], -1).flatten(-2)
def attend(q, k, v, mask): # [1,H,L,D]
    a = q @ k.transpose(-1, -2) * (1.0 / math.sqrt(q.shape[-1])) + mask
    return torch.softmax(a, -1) @ v
@__import__("torch.jit._script", fromlist=["x"])._script_impl
def grow(past, new, voice, lo, hi, first):
    # type: (Tensor, Tensor, Tensor, Tensor, Tensor, Tensor) -> Tensor
    if bool(first): r = voice[:, :, int(lo):int(hi)]
    else: r = torch.cat([past, new], 2)
    return r

vs = [load_file(f"{model}/voices/{v}.safetensors") for v in ("freja", "soren")]
LEN = [int(v["transformer.layers.0.self_attn/offset"][0]) for v in vs]; print("stemmernes længde", LEN, [int(v["transformer.layers.0.self_attn/pad"][0]) for v in vs])
class LmMain(nn.Module):
    def __init__(self, q):
        super().__init__(); self.inp = lm.input_linear; self.bos = lm.bos_emb; self.on = lm.out_norm; self.eos = lm.out_eos; L = lm.transformer.layers
        self.n1 = nn.ModuleList([l.norm1 for l in L]); self.n2 = nn.ModuleList([l.norm2 for l in L])
        self.ip = nn.ModuleList([QLinear(l.self_attn.in_proj, q) for l in L]); self.op = nn.ModuleList([QLinear(l.self_attn.out_proj, q) for l in L])
        self.l1 = nn.ModuleList([QLinear(l.linear1, q) for l in L]); self.l2 = nn.ModuleList([QLinear(l.linear2, q) for l in L])
        for i in range(NL):
            c = torch.cat([v[f"transformer.layers.{i}.self_attn/cache"][:, :, :n] for v, n in zip(vs, LEN)], 2).permute(0, 1, 3, 2, 4)  # [2,1,H,T,D]
            assert not c.isnan().any(); self.register_buffer(f"vk{i}", c[0].clone()); self.register_buffer(f"vv{i}", c[1].clone())
        self.register_buffer("lo", torch.tensor([0, LEN[0]])); self.register_buffer("hi", torch.tensor([LEN[0], sum(LEN)])); self.register_buffer("ln", torch.tensor(LEN))
    def forward(self, seq, text, offset, frames, *kv):
        first = offset[0] == 0
        vid = (text[:, :, 0].sum() > 0.5).long(); lo, hi = self.lo[vid], self.hi[vid]
        x = torch.cat([text, self.inp(torch.where(torch.isnan(seq), self.bos, seq))], 1); L = x.shape[1]
        r = torch.arange(L); pos = offset + r; new = []; mask = None
        for i in range(NL):
            p = self.ip[i](self.n1[i](x)).view(1, -1, 3, H, D); q, k, v = p[:, :, 0], p[:, :, 1], p[:, :, 2]
            q, k, v = rope(q, pos).transpose(1, 2), rope(k, pos).transpose(1, 2), v.transpose(1, 2)
            k = grow(kv[2 * i], k, getattr(self, f"vk{i}"), lo, hi, first); v = grow(kv[2 * i + 1], v, getattr(self, f"vv{i}"), lo, hi, first); new += [k, v]
            if mask is None:
                T = k.shape[2]; mask = ((torch.arange(T).view(1, -1) > (T - L + r).view(-1, 1)).float() * -1e9).view(1, 1, L, T)
            x = x + self.op[i](attend(q, k, v, mask).transpose(1, 2).flatten(2))
            x = x + self.l2[i](F.gelu(self.l1[i](self.n2[i](x)), approximate="tanh"))
        c = self.on(x[:, -1]); e = self.eos(c) - 3.0                     # biblioteket stopper ved > -4, modellen ved > -1
        e = torch.where(frames.view(1, 1) < 6, torch.full_like(e, -100.0), e)
        off = torch.where(offset == 0, self.ln[vid].view(1), offset + L)
        return (c, e, off, frames + seq.shape[1], *new)

class Flow(nn.Module):
    def __init__(self): super().__init__(); self.f = lm.flow_net
    def forward(self, c, s, t, x): return self.f(c, s, t, x)
class Text(nn.Module):
    def __init__(self): super().__init__(); self.e = lm.conditioner.embed
    def forward(self, t): return self.e(t)
class Voice(nn.Module):
    def forward(self, a): return a[:, :, :1].expand(1, 1, 1024) + 0.0

CTX = 250
class Decoder(nn.Module):
    """latent [1,n,32] -> lyd [1,1,n*1920]; tilstande: offset, 2x(k,v), opsampler, foldninger, diskantfilter"""
    def __init__(self):
        super().__init__(); self.m = mimi; self.std, self.mean = lm.emb_std, lm.emb_mean
        self.fir = nn.Parameter(torch.tensor(tts._fir[::-1].copy(), dtype=torch.float32).view(1, 1, -1)); self.sh = []
        from pocket_tts.modules.conv import StreamingConv1d as C, StreamingConvTranspose1d as T
        self.mods = [mimi.upsample.convtr] + [m for m in mimi.decoder.modules() if isinstance(m, (C, T))]; self.C = C
        for m in self.mods: m._k = (m._effective_kernel_size if isinstance(m, C) else m._kernel_size) - m._stride
        self.stateful = [m for m in self.mods if m._k > 0]
    def init(self):
        s = [torch.zeros(1, dtype=torch.long)] + [torch.zeros(1, 8, 1, 64) for _ in range(4)]
        return s + [torch.zeros(1, m.conv.in_channels if isinstance(m, self.C) else m.convtr.out_channels, m._k) for m in self.stateful] + [torch.zeros(1, 1, 256)]
    def forward(self, lat, offset, *st):
        kv, cs, fs = st[:4], dict(zip([id(m) for m in self.stateful], st[4:-1])), st[-1]; out = {}
        def conv(m, x):
            if isinstance(m, self.C):
                if m._k == 0: return m.conv(x)
                x = torch.cat([cs[id(m)], x], -1); out[id(m)] = x[..., -m._k:]; return m.conv(x)
            y = m.convtr(x); k = m._k; head = y[..., :k] + cs[id(m)]; tail = y[..., -k:]; b = m.convtr.bias
            out[id(m)] = tail if b is None else tail - b[:, None]
            return torch.cat([head, y[..., k:-k]], -1)
        x = conv(self.m.upsample.convtr, self.m.quantizer((lat * self.std + self.mean).transpose(1, 2))).transpose(1, 2)
        L = x.shape[1]; r = torch.arange(L); pos = offset + r; nk = []; mask = None
        for i, l in enumerate(self.m.decoder_transformer.transformer.layers):
            p = l.self_attn.in_proj(l.norm1(x)).view(1, -1, 3, 8, 64); q, k, v = p[:, :, 0], p[:, :, 1], p[:, :, 2]
            q, k, v = rope(q, pos).transpose(1, 2), rope(k, pos).transpose(1, 2), v.transpose(1, 2)
            k, v = torch.cat([kv[2 * i], k], 2), torch.cat([kv[2 * i + 1], v], 2); nk += [k[:, :, -CTX:], v[:, :, -CTX:]]
            if mask is None:
                T = k.shape[2]; pk = offset + L - T + torch.arange(T); d = pos.view(-1, 1) - pk.view(1, -1)
                mask = (((pk.view(1, -1) < 0) | (d < 0) | (d >= CTX)).float() * -1e9).view(1, 1, L, T)
            x = x + l.layer_scale_1(l.self_attn.out_proj(attend(q, k, v, mask).transpose(1, 2).flatten(2)))
            x = x + l.layer_scale_2(l.linear2(F.gelu(l.linear1(l.norm2(x)), approximate="tanh")))
        z = x.transpose(1, 2)
        for l in self.m.decoder.model:
            if id(l) in [id(m) for m in self.mods]: z = conv(l, z)
            elif hasattr(l, "block"):
                h = z
                for b in l.block: h = conv(b, h) if isinstance(b, self.C) else b(h)
                z = z + h
            else: z = l(z)
        z = z * ((offset * 120 + torch.arange(z.shape[-1])).float() / 119).clamp(max=1.0)   # blød start på 5 ms
        z = torch.cat([fs, z], -1)
        return (F.conv1d(z, self.fir), offset + L, *nk, *[out[id(m)] for m in self.stateful], z[..., -256:])

# ---- 1. Regner omlægningen det samme ud som originalen? (uden tilfældighed: temperatur 0)
def generate(main, text, vid):
    st = [torch.zeros(1, dtype=torch.long), torch.zeros(1, dtype=torch.long)] + [torch.zeros(1, H, 1, D) for _ in range(2 * NL)]; e0 = torch.zeros(1, 0, 32); t0 = torch.zeros(1, 0, 1024)
    _, _, *st = main(e0, torch.full((1, 1, 1024), float(vid)), *st); _, _, *st = main(e0, lm.conditioner(torch.tensor([lm.conditioner.tokenizer.encode(text)])), *st)
    cur = torch.full((1, 1, 32), float("nan")); o = torch.zeros(1, 1); w = torch.ones(1, 1); lat = []
    for _ in range(300):
        c, e, *st = main(cur, t0, *st)
        if e.item() > -4: break
        cur = lm.flow_net(c, o, w, torch.zeros(1, 32))[None]; lat.append(cur)
    return torch.cat(lat, 1)
def decode(dec, lat, n=15):
    s = dec.init(); a = []
    for i in range(0, lat.shape[1], n): y, *s = dec(lat[:, i:i + n], *s); a.append(y.flatten())
    return torch.cat(a)
TXT = "Vi skal huske at sende ansøgningen, inden fristen udløber på fredag."
dec = Decoder().eval(); M.temp = 0.0; ref = {}
for vid, v in enumerate(("freja", "soren")):
    a = torch.tensor(np.concatenate(list(tts._raw(TXT, v)))); b = decode(dec, generate(LmMain(False).eval(), TXT, vid))[128:]; q = decode(dec, generate(LmMain(True).eval(), TXT, vid))[128:]
    n = min(len(a), len(b)) - 200; print(f"{v}: original {len(a)/24000:.2f} s, omlagt {len(b)/24000:.2f} s, største forskel {float((a[:n]-b[:n]).abs().max()):.5f} (lydens top {float(a.abs().max()):.2f}); pakket udgave {len(q)/24000:.2f} s", flush=True)
    np.save(f"{out}/ref-{v}.npy", b.numpy())

# ---- 2. Skriv filerne
# Trinnet indsætter kun onnxscript-funktioner. Der er ingen registreret her, så det springes over (kræver ellers pakken onnx).
from torch.onnx._internal.torchscript_exporter import onnx_proto_utils as _pu
_pu._add_onnxscript_fn = lambda b, c: b
def save(mod, args, name, ins, outs, dyn):
    torch.onnx.export(mod, args, f"{out}/{name}", input_names=ins, output_names=outs, dynamic_axes=dyn, opset_version=18, dynamo=False, custom_opsets={"com.microsoft": 1}, do_constant_folding=True)
    print(name, round(os.path.getsize(f"{out}/{name}") / 1e6, 1), "MB", flush=True)
kin = [f"{a}{i}" for i in range(NL) for a in "kv"]; kout = [x + "_ny" for x in kin]
args = (torch.zeros(1, 1, 32), torch.zeros(1, 2, 1024), torch.tensor([7]), torch.tensor([3]), *[torch.zeros(1, H, 7, D) for _ in kin])
dyn = {"seq": {1: "S"}, "text": {1: "T"}, **{k: {2: "P"} for k in kin}, **{k: {2: "P2"} for k in kout}}
for q, n in ((True, "lm_main.int8.onnx"), (False, "lm_main.onnx")):
    if q or "--fp32" in sys.argv: save(LmMain(q).eval(), args, n, ["seq", "text", "offset", "frames"] + kin, ["cond", "eos", "offset_ny", "frames_ny"] + kout, dyn)
save(Flow().eval(), (torch.zeros(1, 1024), torch.zeros(1, 1), torch.ones(1, 1), torch.zeros(1, 32)), "lm_flow.onnx", ["c", "s", "t", "x"], ["v"], {})
save(Text().eval(), (torch.zeros(1, 5, dtype=torch.long),), "text_conditioner.onnx", ["tokens"], ["emb"], {"tokens": {1: "T"}, "emb": {1: "T"}})
save(Voice().eval(), (torch.zeros(1, 1, 3),), "encoder.onnx", ["audio"], ["voice"], {"audio": {2: "N"}})
ini = dec.init(); names = ["offset", "k0", "v0", "k1", "v1"] + [f"c{i}" for i in range(len(dec.stateful))] + ["fir"]
ex = [torch.tensor([32])] + [torch.zeros(1, 8, 33, 64) for _ in range(4)] + ini[5:]
save(dec, (torch.zeros(1, 3, 32), *ex), "decoder.onnx", ["latent"] + names, ["audio"] + [n + "_ny" for n in names], {"latent": {1: "n"}, "audio": {2: "N"}, **{k: {2: "P"} for k in names[1:5]}, **{k + "_ny": {2: "P2"} for k in names[1:5]}})
sp = lm.conditioner.tokenizer.sp; n = sp.vocab_size()
json.dump({sp.id_to_piece(i): i for i in range(n)}, open(f"{out}/vocab.json", "w"), ensure_ascii=False); json.dump({sp.id_to_piece(i): sp.get_score(i) for i in range(n)}, open(f"{out}/token_scores.json", "w"), ensure_ascii=False)
print("ordstykker", n, "bytestykker", sum(sp.is_byte(i) for i in range(n)))
