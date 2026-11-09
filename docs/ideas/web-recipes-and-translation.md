# Idea: read any website, with translation

> **Status: idea, not planned.** From a Nov 9 2026 discussion. Goal: point the app at an arbitrary site that has the text, let it click through anything needed on load (e.g. pick a language), extract the chapter, and show it in the reader. Optionally translate it, with a glossary that keeps proper nouns consistent.

## Web recipes: a no-code source that runs in a real browser

LNReader plugins parse static HTML with cheerio. They can't click buttons or run the site's scripts. A **recipe** instead drives a hidden browser, the offscreen WebView we already validated on Android:

1. **Steps:** a short list of actions per site:
   - open the URL
   - wait for an element
   - click an element (e.g. the "English" button)
   - set a cookie or `localStorage` value (often how a language choice is remembered, so later loads skip the click)
   - scroll to load more
   - extract the HTML of the content element
2. **Navigation:** either a table-of-contents page (a selector for the chapter links) or "next chapter" links followed from chapter to chapter.
3. **Point-and-click authoring:** in the in-app browser you tap the element to click, then tap the chapter text. The app works out the CSS selectors and records the steps, so no code is needed. Recipes are small JSON files that can be shared.
4. **The output goes through the same cleaning and reader** as plugin chapters.

Trade-offs: a full page load per chapter (around 1–3 s) is slower than a plugin's direct request. Preloading the next chapter hides it while reading. Requests are rate-limited like any source.

Architecture fit: a recipe is a second kind of source next to LNReader plugins, behind the same app-level source interface (as would a Mihon backend be). Library, reading state and downloads don't care which kind a novel comes from.

## Translation

- **Where it sits:** after cleaning, before display. Translate paragraph by paragraph, keeping paragraphs aligned with the original. That enables:
  - tap a paragraph to see the original
  - an optional side-by-side or interleaved bilingual view
  - positions (text anchors) that work in both
- **Caching:** translations are cached like downloads, keyed by chapter, target language and glossary version. Re-reading costs nothing. The next chapter's translation is prefetched while you read.
- **Engines:** pluggable.
  - LLMs (your own Claude/OpenAI key, or a local model on desktop) give the best results for fiction, because they can be given context.
  - Classic machine translation (DeepL, Google) is cheaper and faster.
  - On-device translation works offline at lower quality.

### Glossary of proper nouns

Machine-translated web novels often render the same name or term differently from chapter to chapter. A per-novel glossary fixes that:

- **Entries:** source term → chosen translation, with a type (character, place, sect, technique, title) and notes.
- **Building it:** when a chapter is translated, the engine also lists new proper nouns with proposed translations. These are added as suggestions for you to accept or edit. You can also add entries by long-pressing a term in the reader.
- **Using it:** only the glossary entries that occur in a chapter are passed to the engine, plus a short summary of recent chapters for context. This keeps requests small and translations consistent.
- **Synergy:** for foreign-language novels, the glossary is the character and term index from the [reading companion](reading-companion.md) idea: same data, same "who is this?" cards.

## Notes

- Personal use: recipes and translations stay on your devices (synced to your account at most), with no sharing of translated text.
- Cost control as in the reading-companion idea: on demand, only the chapters you read, small models for routine chapters.
