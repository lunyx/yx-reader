# Reading aloud (TTS)

Proposal, not built. Discussed with the user on Nov 17 2026; the decisions are not made yet.

## Shape

- **Speech engine behind our own interface** (like the JS engine): `speak(text)`, pause, stop, voice and rate, progress, completion. System voices (`flutter_tts`: Android, iOS, macOS, Windows, not Linux) are one adapter; on-device neural voices (`sherpa_onnx`) are another.
- **What is spoken:** the text of each block of the chapter in order. Images are skipped, footnote markers ("[1]") are left out, trailing notes are optional, a scene break is a pause, the chapter title is announced, and at the end it continues into the next chapter.
- **Follow-along:** the current paragraph is highlighted and scrolled into view; the saved position moves with it (forward-only, as always), so Continue and the read rule work. Word highlighting only where the engine reports word positions (system voices, some); neural voices give audio only, so sentence level.
- **Background and controls (Android first):** `audio_service` + `audio_session` for the media notification, lock screen, headset buttons and audio focus. It doesn't support Windows or Linux, so desktop has in-app controls first. Needs a spike to see it coexist with our own `MainActivity` and download service; the fallback is our own media session.
- **Page-turn shortcuts** (volume keys, keyboard) stand down while speaking.
- Order: (1) engine and in-app controls, (2) background play and media controls, (3) sleep timer, shared text rules (junk lines), more voices.

## Natural voices: findings so far

The benchmark app is in [`spikes/tts`](../../spikes/tts). It speaks the same text with each model and reports speed, CPU seconds per minute of speech (the battery cost), memory, and whether live playback would have gaps.

- **`sherpa_onnx` 2.0 removed the built-in espeak-ng phonemizer** (changelog 2.0.0, "Remove espeak-ng and piper-phonemize"). Piper, Kokoro v0.19 and Kitten all depend on it; `dataDir` is "deprecated and ignored". Only models with a lexicon (Kokoro v1.0 multi-lang) work on 2.x. The benchmark is pinned to 1.13.8, the last release that has it. Staying on 1.13.x or supplying our own phonemes (an espeak-ng binding would bring its GPL-3.0 licence) is a decision for later.
- **Computer measurements** (4-core Xeon at 2.1 GHz, 2 threads, 14 paragraphs of chapter 1; not a phone, only the ratios mean anything):

| Model | Download | Work per second of audio | CPU-seconds per minute of speech | Live playback |
|---|---|---|---|---|
| Piper lessac (medium) | 64 MB | 0.07 | 9 | no gaps |
| Kitten nano v0.8 (int8) | 30 MB | 0.34 | 37 | 2 gaps, 2.7 s |
| Kokoro v1.0 (int8) | 126 MB | 1.28 | 129 | 5 gaps, 36 s |
| Kokoro v0.19 (int8) | 98 MB | 1.43 | 141 | 7 gaps, 54 s |

  Kokoro costs about 15 times Piper's CPU per minute of speech, so even where it keeps up it keeps several cores busy, which is a battery and heat cost. The next step is the same run on the user's phone (arm64, big and little cores), plus listening to the samples to judge quality.
- Licences: Kokoro and Kitten weights Apache-2.0; Piper's engine is GPL-3.0 and each voice has its own terms (lessac: the Blizzard 2013 licence).
