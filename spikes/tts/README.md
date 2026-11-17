# TTS benchmark (spike)

Measures natural-sounding on-device voices on a real phone: speed, CPU time per
minute of speech (what the battery pays), memory and gaps you would hear. It plays
the chapter live as it is made (a paragraph at a time in a background isolate, at most
20 s ahead of what is playing), like a real reader would, so you can compare voices by ear. See [reading aloud](../../docs/architecture/tts.md).

- Pinned to `sherpa_onnx` **1.13.8**: 2.0.x removed the built-in espeak-ng phonemizer,
  which Piper, Kokoro v0.19 and Kitten need (only models with a lexicon, such as
  Kokoro v1.0, still work on 2.x).
- The text is chapter 1 of a web novel, kept out of git (`assets/chapter1.txt`, ignored).
  Put any plain text there, one paragraph per line.
- Models are downloaded in the app from the sherpa-onnx releases.
- `test/bench_test.dart` runs the same code on a computer (a sink that only counts instead of a speaker) against unpacked models:
  `TTS_MODELS_DIR=<dir with the .d folders> TTS_LIB_DIR=<sherpa_onnx_linux/linux/x64> LD_LIBRARY_PATH=$TTS_LIB_DIR flutter test`.
  Its speeds are that computer's, not a phone's.
- Build: `flutter build apk --release --split-per-abi --target-platform android-arm64`.
