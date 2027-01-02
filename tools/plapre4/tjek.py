"""Passer biblioteket med originalen? (1) samme lyd uden tilfældighed (2) samme ordstykker for alle prøvetekster."""
import json, sys, numpy as np, soundfile as sf, sentencepiece as spm
from pathlib import Path
O, M, mappe = sys.argv[1:4]
for i, v in enumerate(("freja", "soren")):
    a = np.load(f"{O}/ref-{v}.npy"); b = sf.read(f"{mappe}/nul-{i}/00.wav")[0][128:]; n = min(len(a), len(b)); best = max((np.corrcoef(a[max(0,d):n+min(0,d)], b[max(0,-d):n-max(0,d)])[0,1], d) for d in range(-5, 6))
    print(v, f"original {len(a)/24000:.2f} s, biblioteket {len(b)/24000:.2f} s, samme bølgeform: {best[0]:.4f} (forskudt {best[1]})")
sp = spm.SentencePieceProcessor(model_file=f"{M}/tokenizer.model"); V = json.load(open(f"{O}/vocab.json")); P = json.load(open(f"{O}/token_scores.json"))
B = {k.encode(): (P[k], i) for k, i in V.items()}; W = max(map(len, B))
def enc(t):
    t = t.replace(" ", "▁"); t = (t if t.startswith("▁") else "▁" + t).encode(); n = len(t); dp = [-1e30] * n + [0.0]; bk = [None] * n
    for i in range(n - 1, -1, -1):
        for j in range(i + 1, min(n, i + W) + 1):
            x = B.get(t[i:j])
            if x and x[0] + dp[j] > dp[i]: dp[i] = x[0] + dp[j]; bk[i] = (j, x[1])
        if bk[i] is None: k = f"<0x{t[i]:02X}>"; dp[i] = P[k] + dp[i + 1]; bk[i] = (i + 1, V[k])
    o, i = [], 0
    while i < n: i, d = bk[i]; o.append(d)
    return o
tot = bad = 0
for f in sorted(Path(mappe).glob("*.klar")):
    for l in f.read_text().splitlines():
        if not l.strip(): continue
        tot += 1; a, b = sp.encode(l), enc(l)
        if a != b: bad += 1; print("FORSKEL", f.name, repr(l[:70])); print("  ", [sp.id_to_piece(x) for x in a if x not in b][:8], [sp.id_to_piece(x) for x in b if x not in a][:8])
print("tekster", tot, "med andre ordstykker", bad)
