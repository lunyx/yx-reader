# Text to speech (TTS)

**Built** (Nov 22 2026, tested on Windows; Android build pending): reading in the reader with Microsoft's online voices, highlighting, following and navigation. Media controls, pause and resume added Nov 23 2026. TTS outside the reader and reusing fetched audio added Nov 23 2026. Android Auto (library, resuming, progress saved by TTS) added Nov 23 2026, tested in a car (user, Dec 5 2026). No sleep timer (user, Nov 23 2026). The voice decision is in [open decisions](../open-decisions.md#decided). Called "TTS" in the app (user, Nov 22 2026), not "read aloud".

## How it works

Code: `app/lib/tts/`.

- **Engines behind our own interface** (`SpeechEngine`, like the JS engine): `speak(script, from)` gives progress as (paragraph, sentence), `stop`. Two adapters:
  - `EdgeSpeechEngine`: Microsoft's online neural voices (the ones Edge reads with) through `flutter_edge_tts`. Unofficial: Microsoft offers the service for Edge, guards it with a token the package reproduces, and can change or block it. Free, same voice on every platform, needs a connection. Custom SSML (`<break>`) is refused by the service, so no pauses of our own.
  - `SystemSpeechEngine`: the platform's own voice (`flutter_tts`), a sentence at a time. The fallback whenever Edge can't deliver, and the whole engine with **Use system voice only** (no data at all).
- **What is spoken** (`spoken_text.dart`): each text block of the chapter from the first whole line on screen, split into sentences that keep their place in the displayed text (for highlighting) and say it without footnote markers, invisible or control characters (they make the SSML invalid), respelled by the pronunciations. Sentences with nothing to say ("…", "***") are left out: Edge returns no audio for them. Images and scene breaks are skipped; notes shown as popups are skipped, notes on the page are read.
- **Continuing:** into the following chapters (setting, on by default) only if a chapter is already on the device, loaded by the reader or saved; at the first that isn't, it stops. TTS never fetches a chapter's text. Local EPUBs follow the same rule.
- **Requests to Edge:** the first is one paragraph so speech starts at once, then about 250 and 500 characters (a long request takes 3 to 8 seconds to come back, so at the start smaller ones arrive in time), then short paragraphs merged up to the limit (1,000 characters by default). A paragraph over three times the limit is cut into sentence groups (the service refuses very long requests). One request at a time, at most one a second once 30 s of audio is in hand. Audio is 48 kbit/s MP3 (about 20 MB an hour), buffered ahead (5 minutes by default) so a dead zone shorter than that isn't heard.
- **Failures:** a request that receives nothing for the stalled-request limit (10 s) is dropped and tried again; a failed request is retried after 15 s, then every 30 s, for as long as TTS runs, while the buffer plays. When the part due isn't ready after the wait (3 s), the system voice reads it and Edge takes over again as soon as a request works.
- **Timing and highlighting:** Edge's word timings (offset and word, no position in the text) are matched in order through the request's text to find when each sentence and each word starts (`speechMarks`), then followed with the player's position. The system voice reports words through its progress callback. The spoken sentence gets a translucent accent-coloured background (25%) over the displayed text.
- **Following:** the page only moves when the spoken sentence starts in the bottom fifth of the screen or off it; then it scrolls smoothly so it sits a third of the way down. Starting never moves the page. The page cover of tap paging is off while TTS reads. The header and footer hide once speech starts.
- **Navigating moves the voice:** scrolling, dragging, the wheel or a page turn while TTS is on; once the page has been still for a second (a fling's glide counts as movement), reading restarts at the first line whose letters are wholly on screen (a line cut at the top edge doesn't count; measured by its letters, not its line spacing). A chapter jump replaces the reader screen; TTS lives in an app-wide `TtsController`, so it carries on in the new chapter. Leaving the reader doesn't stop it (user, Nov 23 2026): it stops from the reader's button or the media controls, or at the end of what can be loaded.
- **Chapters come from the reading session** (`ReadingSession`, `app/lib/reader/reading_session.dart`): the novel's chapters and their loading, shared by the reader screen and TTS. It loads a chapter and its neighbours (`loadAround`) where you are: where the screen shows, or where playback is, so it keeps loading ahead with the reader closed, exactly as reading by hand would, and saves what it loads when "Save chapters as you read" is on. TTS prepares speech minutes ahead of playback; when that reaches a chapter still loading it takes it once the session has it (`whenLoaded`), and the reading ends where a chapter can't be loaded. The session ends when neither the screen nor TTS uses it.
- **Pause and resume:** `TtsController.pause()` stops the voice and keeps TTS on; `resume()` starts again at the beginning of the interrupted word in the displayed text (`wordStart`). Words are tracked by their index in the sentence, so a respelling stays aligned; when a respelling changes how many words are said, resuming goes back to the sentence's start.
- **Fetched audio is reused** (`planReuse`): audio is kept after it plays (the "Keep played audio" setting, 1 minute by default) and when reading moves elsewhere with audio still buffered (up to the buffer setting). A jump, previous, next or resume that starts where kept audio says the same text plays it again from that sentence (or the resumed word's timing) and follows the kept parts of that reading while every sentence matches; fetching takes over at the first paragraph that isn't kept. Matching is by the exact text said, so another novel, respelling or edited text never plays the wrong audio. A jump keeps the same engine (and its kept audio); a new start builds a new one.
- **Media controls** (`MediaControls`, over the `flutter_media_session` plugin, 3.3.0-pre.1 or later for Android Auto support, which we contributed in [PR #65](https://github.com/wyrindev/flutter-media-session/pull/65)): shown while TTS is on, with the chapter as title, the novel as artist and the cover when the system can load it. Play/pause, next and previous (by paragraph) and stop. The plugin owns audio focus (the voice's player asks for none on Android), so calls pause TTS and navigation prompts pause it instead of ducking it; resuming continues at the interrupted word. On Windows the overlay shows "Unknown Application": the app sets no app ID yet. To be decided with how Windows releases are packaged (user, Nov 23 2026): an MSIX package gives the app its ID and name with no code; with a traditional installer, the runner would set the ID before the window opens (`net.lunyx.yxreader`, `.dev` for debug builds) and the installer's Start Menu shortcut provides the name. The plugin's `setAppId` with a display name creates a Start Menu shortcut itself, which we don't want.
- **Progress** (user, Nov 23 2026): TTS saves where it is speaking as reading does, forward only (Continue goes to the furthest point), at its first sentence, every 5 seconds, at each chapter change and at pause and stop; and it marks a chapter read when it reads to its end and moves on to the next (not on a jump). With a reader open both save; the furthest point wins, usually TTS's sentence. Without this, TTS in the car would leave Continue and the car's resume where the screen last was.
- **Android Auto** (`CarLibrary`, `TtsController.playNovel`): the app is a media app in Android Auto with a library of two tabs (user, Nov 23 2026). **Continue**: the 20 most recently read novels; picking one resumes it where Continue would. **Library**: the library's novels (by name), each a folder only (Android Auto plays an entry that is also playable when it's tapped, so its chapters couldn't be reached): Continue first (plays the novel; "Start reading" before it's opened), then its sections when the novel is grouped by section, then the chapters, in groups of 100 ("Chapters 1–100") when there are more, so no list is longer than 100. A chapter starts at its saved spot, or at its top once it's read, as in the reader's chapter list. TTS then reads with no reader: the novel's reading session loads around the chapter as playback moves, as it does after leaving the reader. Whatever TTS starts on is what the car resumes when it connects (`setResumption`, the novel; the position is the saved one), and a request for the novel already being read carries on instead of starting over (Android Auto sends it again when it reconnects). The library is offered from startup (`main` creates the TTS controller): Android Auto can start the app without a screen (the plugin's shared engine; `MainActivity` extends `FlutterMediaSessionActivity`), when no widgets are built. Because the engine now outlives the screen, the activity's channels are removed when the screen goes, a notification's route reaches a running engine as `open`, and swiping the app away cancels downloads, as ending the engine did. Tapping the media notification opens the reader at what TTS is reading (the plugin marks that intent, `EXTRA_OPENED_FROM_SESSION`, added in PR #65 for this; `MainActivity` sends it to Dart as the `/tts` route), unless a reader of that novel is already showing; with TTS off the app opens as it was.
- **Settings** (reader settings, TTS tab; read when TTS starts): voice (eight English Edge voices, Aria by default), speed (applied by the voice, so the buffer counts listening time), system voice only, continue into the next chapter, pronunciations for this novel and for all novels; advanced: buffer, stalled-request limit, wait before the system voice, retry waits, characters per request, keep played audio (not used yet).
- **Pronunciations:** "written → say as" respellings, whole words, ignoring case, longest first; a novel's entry overrides a global one written the same way. Global ones are an app setting (`ttsDictionary`), a novel's a `novel_setting` row (`tts.dictionary`). Spoken text only; the page is unchanged.
- **Audio files:** temporary files, deleted once played; stopping deletes what was fetched and not played; the folder is emptied the first time TTS runs after the app starts.
- **Platform notes:** Android 11+ needs the `TTS_SERVICE` query in the manifest for the system voice. Windows builds need `nuget.exe` on PATH for `flutter_tts` (`winget install Microsoft.NuGet`). System voices differ by platform (Android: the phone's engine, usually Google's; Windows: Microsoft's older voices).

## Voices tried (Nov 17 and 22 2026)

Everything below was judged by ear before choosing Edge. Samples were made on Windows with the same engines (scripts in the session scratchpad, not kept).

- **System voices** (`flutter_tts`): awful on Windows, and different on every platform, so no consistent voice (user).
- **On-device models through `sherpa_onnx` 1.13.8**: Piper (11 voices), Supertonic 3, Kitten (mini, nano fp32), Pocket TTS: "all kind of bad" (user). Kokoro was ruled out earlier for cost (below).
- **Chatterbox** on the PC's RTX 3080: better, but only 1.5 to 2 times faster than playback on a strong graphics card, and needs a connection to that PC.
- **Edge's online voices**: chosen. The official equivalent is Azure Speech (the same voices, 500,000 characters free a month, then paid per use), the way out if Edge stops working.

The older findings follow.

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
