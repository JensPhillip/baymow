// koer <model> bench | koer <model> gen <stemme 0/1> <seed> <linjefil> <udmappe> [temperatur]
// Kører Plapre 4 nano med præcis det bibliotek, Baymow allerede bygger med (Vendor/sherpa-onnx). Ingen Python.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>
#include "c-api.h"
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static double t0, first;
static int32_t cb(const float *s, int32_t n, float p, void *a) { if (first < 0) first = now() - t0; return getenv("STOP") ? 0 : 1; }
static const SherpaOnnxGeneratedAudio *say(const SherpaOnnxOfflineTts *tts, const char *text, float voice, int seed, float temp) {
  SherpaOnnxGenerationConfig c; memset(&c, 0, sizeof c); char extra[256];
  snprintf(extra, sizeof extra, "{\"temperature\": %g, \"frames_after_eos\": 0, \"max_char_in_sentence\": 400, \"min_char_in_sentence\": 400, \"max_frames\": 700, \"seed\": %d}", temp, seed);
  c.silence_scale = 1; c.speed = 1; c.reference_audio = &voice; c.reference_audio_len = 1; c.reference_sample_rate = 24000; c.num_steps = 1; c.extra = extra;
  first = -1; t0 = now(); return SherpaOnnxOfflineTtsGenerateWithConfig(tts, text, &c, cb, NULL);
}
static int cmp(const void *a, const void *b) { double x = *(double *)a, y = *(double *)b; return (x > y) - (x < y); }
int main(int argc, char **argv) {
  char p[7][1024]; const char *f[] = {"lm_flow.onnx", "lm_main.int8.onnx", "encoder.onnx", "decoder.onnx", "text_conditioner.onnx", "vocab.json", "token_scores.json"};
  for (int i = 0; i < 7; i++) snprintf(p[i], 1024, "%s/%s", argv[1], f[i]);
  SherpaOnnxOfflineTtsConfig c; memset(&c, 0, sizeof c); SherpaOnnxOfflineTtsPocketModelConfig *m = &c.model.pocket;
  m->lm_flow = p[0]; m->lm_main = p[1]; m->encoder = p[2]; m->decoder = p[3]; m->text_conditioner = p[4]; m->vocab_json = p[5]; m->token_scores_json = p[6];
  m->voice_embedding_cache_capacity = 0; c.model.provider = "cpu"; c.model.num_threads = getenv("TRAADE") ? atoi(getenv("TRAADE")) : 2; c.model.debug = getenv("DEBUG") != NULL;
  double l = now(); const SherpaOnnxOfflineTts *tts = SherpaOnnxCreateOfflineTts(&c); if (!tts) { puts("modellen kunne ikke indlæses"); return 1; } l = now() - l;
  if (!strcmp(argv[2], "bench")) {
    const char *t[] = {"Vi skal huske at sende ansøgningen, inden fristen udløber på fredag.",
      "Som et biprodukt frigiver planten ilt gennem bittesmå spalteåbninger på bladets underside, og det er den ilt, som mennesker og dyr indånder, når de trækker vejret hver dag."};
    SherpaOnnxDestroyOfflineTtsGeneratedAudio(say(tts, "Hej med dig.", 0, 1, .3f));
    for (int v = 0; v < 2; v++) for (int k = 0; k < 2; k++) { double a[5], b[5], r[5]; float d = 0;
      for (int i = 0; i < 5; i++) { const SherpaOnnxGeneratedAudio *g = say(tts, t[k], v, i, .3f); b[i] = now() - t0; a[i] = first; d = g->n / 24000.f; r[i] = b[i] / d; SherpaOnnxDestroyOfflineTtsGeneratedAudio(g); }
      qsort(a, 5, 8, cmp); qsort(b, 5, 8, cmp); qsort(r, 5, 8, cmp);
      printf("tråde %d %s %s: %.1f s lyd | første bid %.0f ms, hele sætningen %.0f ms, faktor %.3f\n", c.model.num_threads, v ? "Søren" : "Freja", k ? "lang" : "kort", d, a[2] * 1e3, b[2] * 1e3, r[2]); }
  } else {
    float voice = atof(argv[3]), temp = argc > 7 ? atof(argv[7]) : .3f; int seed = atoi(argv[4]), i = 0; char line[8192], out[1200]; FILE *in = fopen(argv[5], "r"); double s = 0, t = now();
    while (fgets(line, sizeof line, in)) { line[strcspn(line, "\n")] = 0; size_t n = strlen(line); if (!n) continue;
      if (!strchr(".!?:", line[n - 1])) strcat(line, ".");
      const SherpaOnnxGeneratedAudio *g = say(tts, line, voice, seed * 1000 + i, temp); if (!g) { printf("ingen lyd: linje %d\n", i); i++; continue; }
      if (getenv("TID")) printf("TID %zu %.0f %.0f %.2f\n", n, first * 1e3, (now() - t0) * 1e3, g->n / 24000.);
      float top = 0; for (int j = 0; j < g->n; j++) top = fmaxf(top, fabsf(g->samples[j])); float *q = malloc(4 * g->n), k = top > .97f ? .97f / top : 1; for (int j = 0; j < g->n; j++) q[j] = g->samples[j] * k;
      snprintf(out, sizeof out, "%s/%02d.wav", argv[6], i++); SherpaOnnxWriteWave(q, g->n, g->sample_rate, out); s += g->n / 24000.; free(q); SherpaOnnxDestroyOfflineTtsGeneratedAudio(g); }
    printf("%s: %.0f s lyd på %.0f s\n", argv[6], s, now() - t);
  }
  struct rusage u; getrusage(RUSAGE_SELF, &u); printf("indlæsning %.2f s, hukommelse højst %.0f MB\n", l, u.ru_maxrss / 1e6); SherpaOnnxDestroyOfflineTts(tts); return 0;
}
