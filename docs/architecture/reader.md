# Reader

> **Status:** the reading model below (continuous scroll, tap paging, read rule) was **decided by the user** (Nov 9 2026). The rendering approach (WebView) is still a proposal.

## Rendering

- **Why a WebView rather than a native Flutter text renderer:** chapters are arbitrary HTML (images, tables, styling, links), and repositories inject custom JS/CSS into the reader. A WebView renders all of that, and provides text selection, find-in-page and CSS columns for free. A native renderer would mean converting HTML to Flutter widgets, dropping plugin custom JS, and building selection, search and multi-column pagination ourselves.
  - The trade-off: scroll compensation when chapters are added above the viewport has to be written in JS. Natively, Flutter's scroll views solve it with a center sliver.
  - Neither approach makes multi-column layout scroll freely; that's a property of how text flows between columns.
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
  - **Keeping the text still when chapters are added or removed above the viewport.** Prepending the previous chapter, or dropping one far above, changes the height of everything above what you're reading. Without a correction the text you're looking at would jump. Chromium-based WebViews (Android, Windows) correct this automatically with CSS scroll anchoring. WebKit (macOS, iOS, Linux) historically doesn't, so the reader does it itself on every platform:
    1. Note the top visible text anchor and its on-screen offset.
    2. Change the DOM.
    3. Restore that same offset in the same frame.

    To avoid fighting a fling or momentum scroll, chapters above the viewport are only added or removed when scrolling is idle, or while they're well off-screen.
  - Preloaded chapters come from downloads when available, otherwise from the plugin. A chapter counts as opened, and is saved through the download mechanism if "Save chapters as you read" is on, only once it becomes the current chapter.
- **Current chapter** = the chapter containing the top of the viewport. When it changes:
  - the header title updates
  - that chapter's `last_read_at` is stamped, so it becomes "continue reading"
  - its position anchor starts being saved
- **Read rule:** a chapter is marked read **as soon as any text of the next chapter is visible** (an `IntersectionObserver` on the next chapter's first text block). A chapter you scroll back up into is never unmarked.
- **End of the list:** after the last available chapter, an end marker with "check for new chapters".
- **Positions** are per-chapter text anchors (offset into that chapter's normalized text plus a quote, see [local data](local-data.md#positions-in-the-text-reading-progress-bookmarks-highlights-notes)). Each chapter's text is normalized on its own, so loading or dropping neighbours never changes an anchor.

## Wide screens and two-page spreads (proposal)

Long lines are hard to read: around 45–75 characters per line is comfortable. Landscape tablets, an unfolded Fold turned sideways, and desktop windows can be far wider than that.

- **Always:** text is a single centered column capped at a comfortable line length (about 70 characters at the current font size), with the extra width as margins. This alone handles most wide windows.
- **Two-page spreads ("book" layout):** when the window is wide enough for **two** comfortable columns, text can be laid out as an open book: two side-by-side pages per screen. Spreads still flow continuously across chapters.
  - Text flows from the bottom of the left page to the top of the right page, so each spread must be exactly one screen tall: you read the left page top to bottom, then the right page top to bottom, without scrolling. Spreads can still be **stacked vertically and scrolled**, like a PDF viewer's continuous two-page view. A free scroll position then shows the bottom of one spread and the top of the next, so scrolling **snaps to spreads**. Taps move one spread. The same rules apply: tap zones, preloading, current chapter, read when next-chapter text is visible.
  - On dual-screen devices with a physical hinge gap, the gutter aligns to the hinge (Flutter's `DisplayFeature` reports it).
- **Setting: two-page spreads = Auto (default) / Off / On.** Auto turns spreads on when the window is landscape **and** wide enough for two columns of at least ~40 characters each plus a gutter. Otherwise it uses the single capped column.

  So an unfolded Fold held upright (nearly square) stays single-column, turning it sideways switches to spreads, and a narrow desktop window stays single-column. Switching at any time keeps your place via the text anchor.

## Layout changes

Window size changes (foldables, rotation, desktop resizing) and font changes re-lay out the text and return to the anchored line in the current chapter.

## Later

- Footnotes: detect references (in-page links, `<sup>` markers, `[n]` markers matched to an end-notes list) and turn them into two-way links: tap for a popup, jump to the note, and back.
