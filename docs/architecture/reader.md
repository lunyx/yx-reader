# Reader

> **Status:** the reading model below (continuous scroll, tap paging, read rule) was **decided by the user** (Nov 9 2026). The rendering approach (WebView) is still a proposal.

## Rendering

- Proposed for phase 1: a **WebView-based reader**, porting the behavior of `assets/reader/js` from the [reference source](../overview.md#reference-source): in-chapter search, text removal/replace. Reuse that JS directly where licensing (MIT) and structure allow.
- A native Flutter text renderer is a possible later improvement, not a v1 goal (chapters are arbitrary HTML).
- Sanitize chapter HTML before rendering.

## Reading model: one continuous column across chapters

Unlike LNReader, which shows one chapter at a time with a separate page mode:

- **Infinite vertical scrolling.** Chapters are laid out one after another in a single scrolling column, with a chapter-title divider between them. You scroll from the end of one chapter straight into the next, or back into the previous one.
- **Tap paging always works.** Tapping the right side of the screen advances one screenful; tapping the left side goes back one. The center toggles the reader UI.
  - A screenful is the viewport height minus a small overlap, **snapped to a line boundary** (measured with DOM `Range` rects), so no line is ever cut in half or skipped.
  - Tap zones are configurable (e.g. both sides advance, for one-handed reading).
- **Setting: disable scrolling.** Swipe scrolling is turned off and only taps move the text. That gives page-turn behavior on the same continuous column, with no separate page mode to maintain.
- **Preloading:** the current chapter plus the **previous and next** chapters are kept loaded, giving the illusion of one endless text.
  - When the reader moves into the next chapter, the one after it starts loading and the chapter two behind is dropped.
  - Dropping content above the viewport shifts everything up, so the reader compensates the scroll position itself. WebKit, which Apple platforms and Linux use, doesn't support CSS scroll anchoring (`overflow-anchor`), so it can't be left to the browser.
  - Preloaded chapters come from downloads when available, otherwise from the plugin. A chapter counts as opened, and is saved through the download mechanism if "Save chapters as you read" is on, only once it becomes the current chapter.
- **Current chapter** = the chapter containing the top of the viewport. When it changes:
  - the header title updates
  - that chapter's `last_read_at` is stamped, so it becomes "continue reading"
  - its position anchor starts being saved
- **Read rule:** a chapter is marked read **as soon as any text of the next chapter is visible** (an `IntersectionObserver` on the next chapter's first text block). A chapter you scroll back up into is never unmarked.
- **End of the list:** after the last available chapter, an end marker with "check for new chapters".
- **Positions** are per-chapter text anchors (offset into that chapter's normalized text plus a quote, see [local data](local-data.md#positions-in-the-text-reading-progress-bookmarks-highlights-notes)). Each chapter's text is normalized on its own, so loading or dropping neighbours never changes an anchor.

## Layout changes

Window size changes (foldables, rotation, desktop resizing) and font changes re-lay out the text and return to the anchored line in the current chapter.

## Later

- Footnotes: detect references (in-page links, `<sup>` markers, `[n]` markers matched to an end-notes list) and turn them into two-way links: tap for a popup, jump to the note, and back.
