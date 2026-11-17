# Reading aloud (TTS)

**On hold** (user, Nov 17 2026). Proposal, not built; nothing here is decided.

Why it was paused: after trying the benchmark on the phone, the voices still sounded awkward on names, and speaking a paragraph in separate pieces (to add pauses at punctuation) loses the sentence's context, so the intonation suffers. Piper was the best of the voices tried but not good enough yet. These findings stay for when it is picked up again (the benchmark app is in git history, see below). Things worth trying then: system voices (`flutter_tts`) first, since they cost no download and handle names with the phone's own engine; sentence-sized pieces with the pause added by the engine instead of ours; newer neural models.

## Shape

- **Speech engine behind our own interface** (like the JS engine): `speak(text)`, pause, stop, voice and rate, progress, completion. System voices (`flutter_tts`: Android, iOS, macOS, Windows, not Linux) are one adapter; on-device neural voices (`sherpa_onnx`) are another.
- **What is spoken:** the text of each block of the chapter in order. Images are skipped, footnote markers ("[1]") are left out, trailing notes are optional, a scene break is a pause, the chapter title is announced, and at the end it continues into the next chapter.
- **Follow-along:** the current paragraph is highlighted and scrolled into view; the saved position moves with it (forward-only, as always), so Continue and the read rule work. Word highlighting only where the engine reports word positions (system voices, some); neural voices give audio only, so sentence level.
- **Background and controls (Android first):** `audio_service` + `audio_session` for the media notification, lock screen, headset buttons and audio focus. It doesn't support Windows or Linux, so desktop has in-app controls first. Needs a spike to see it coexist with our own `MainActivity` and download service; the fallback is our own media session.
- **Page-turn shortcuts** (volume keys, keyboard) stand down while speaking.
- Order: (1) engine and in-app controls, (2) background play and media controls, (3) sleep timer, shared text rules (junk lines), more voices.

## Natural voices: findings so far

The benchmark app was `spikes/tts` (removed from the repository on Nov 17 2026; the last commit that has it is `ee897d0`, so `git show ee897d0:spikes/tts/README.md` and a checkout of that commit get it back). It speaks the same text with each model and reports speed, CPU seconds per minute of speech (the battery cost), memory, and whether live playback would have gaps.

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

## Phone measurements (user's phone, Nov 17 2026)

Live playback of chapter 1, 2 threads, each run stopped early after 25 to 39 s of audio (so no long-run heating shows yet).

| Model | Work per second of audio | CPU-seconds per minute of speech | First sound | Gaps heard | Memory after load (highest) |
|---|---|---|---|---|---|
| Piper lessac | 0.09 | 13 | 0.7 s | none | 528 MB (750) |
| Kitten nano v0.8 | 0.22 | 21 | 1.2 s | none | 253 MB (434) |
| Kokoro v0.19 | 0.84 | 75 | 2.7 s | 2, 13.7 s | 961 MB (1,256) |
| Kokoro v1.0 | 0.99 | 92 | 2.6 s | 2, 17.3 s | 1,481 MB (1,750) |

- The phone is as fast as the test computer or faster, so speed is not the problem; cost is. Kokoro averages about 1.5 cores while speaking (an hour of audio is 75 to 92 CPU-minutes against Piper's 13) and holds 1 to 1.5 GB.
- Kokoro's gaps come from paragraph-sized chunks at a speed near 1.0 (a short first paragraph, then a long one). Sentence chunks and a few seconds of buffering before starting would help but leave almost no margin if the phone heats up.
- Memory figures are an upper bound: models share one app process, so later runs include memory left by earlier ones.
- Leaning (not decided): Piper as the neural default, system voices as the fallback, Kokoro only as an optional high-quality download with a warning. Voice quality is still to be judged by ear.

## Listening notes (user, Nov 17 2026)

- Piper was the best. It lacked pauses at punctuation, and sounded a little artificial.
- Every model mispronounced the character's name ("Li Qi Ye"), as expected for romanised Chinese names.
- Kokoro and Kitten (int8) had background static; Piper did not. Probably the int8 quantisation (not verified).

What follows from it, and what the benchmark now lets you try:
- **Pauses are ours to add.** The voice's own pauses are short, so a paragraph is cut at its punctuation (comma, semicolon/colon/dash/ellipsis, sentence end, paragraph end), each piece is spoken on its own and silence of a set length follows. Abbreviations ("Mr.") and numbers ("3.5") are not cut. The pause lengths are sliders in the benchmark.
- **Pronunciation is a respelling list** (`Li Qi Ye = Lee Chee Yeh`), applied to the spoken text only, longest first, whole words. It would share the planned find/replace rules (global and per novel) rather than be a separate feature, since it works for every engine.
- **Naturalness:** other Piper voices (16 in the benchmark, including the larger "high" ones) and Piper's own tuning (voice variation, timing variation, length).
