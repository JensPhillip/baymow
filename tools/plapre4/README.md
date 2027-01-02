# Freja og Søren (Plapre 4 nano) til Baymow

Laver stemmerne Freja og Søren om, så de kan køre med det stemmebibliotek, Baymow allerede bruger (sherpa-onnx 1.13.8).
Appen henter pakken, som `pak.sh` laver (AP-105). Resultatet står i `docs/TEKNISK-VURDERING.md`.

- `omlaeg.py <model> <ud>` laver modellen fra Hugging Face (`syvai/plapre-4-nano`, udgave `e6f18e8c826a6023d92d9960c1ec05d845834f83`)
  om til de syv filer, biblioteket skal bruge. Kræver Python med `pocket-tts` 4.0.1. Den sammenligner først med originalen.
  `--fp32` laver også den upakkede udgave.
- `pak.sh <ud>` samler filerne og `LICENS.txt` i `build/stemmer/` og skriver kontrolsummen, som skal stå i `DownloadableVoice.catalog`.
- `koer.c` er et lille prøveprogram, der bygges mod `Vendor/sherpa-onnx/lib`. Ingen Python.
- `tjek.py <ud> <model> <mappe>` ser efter, om biblioteket giver samme lyd og deler teksten ens. Mappen skal have `nul-0/00.wav` og
  `nul-1/00.wav` (lavet med `koer … gen` og temperatur 0) og teksterne som `*.klar`.

Det særlige ved omlægningen:

- Stemmerne er gemt som modellens hukommelse, ikke som lyd. De er derfor bygget ind i `lm_main`, og referencelydens ene prøve vælger
  stemmen: 0 er Freja, 1 er Søren.
- Biblioteket stopper ved -4, modellen ved -1, så stopsignalet er flyttet 3.
- Modellens filter til de lyse toner er bygget ind i `decoder`.

Modellen er CC BY 4.0 (syv.ai, bygget på Kyutais Pocket TTS). Lægges den omlagte udgave ud, skal begge nævnes, og der skal stå, at den er ændret.
