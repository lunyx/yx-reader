# Reader

> **Status:** the reading model (continuous scroll, tap paging, read rule) and native rendering of cleaned content were **decided by the user** (Nov 9 2026). Two-page spreads are a proposal.

## Rendering: native Flutter, from cleaned content

Decided by the user (Nov 9 2026). The reader never shows a site's HTML as-is: the point is a clean, customizable reading experience.

1. **Clean.** The plugin's chapter HTML is reduced, in Dart, to a simple block list:
   - paragraphs with inline bold, italic, underline, strikethrough, superscript, subscript and links
   - headings, scene breaks (`<hr>`, or lines like `***`), block quotes and lists
   - footnote markers
   - images, which are rare in web novels: occasional illustrations or translator notes. Off by default, shown as a tap-to-load placeholder.

   Site styles, classes, fonts, colors, scripts, iframes and ads are dropped. Junk-text rules (find/replace/remove) apply here.
2. **Render natively.** Each block is a Flutter text widget in a lazily built scrolling list. The user's font, size, line height, text color, background, margins and alignment apply directly, the same on every platform. Bundled fonts look identical everywhere.

Why native rather than a WebView:
- Infinite cross-chapter scrolling uses Flutter's center-sliver scrolling, so there's no JS scroll compensation and no browser-engine differences between platforms.
- Exact line metrics, for line-snapped tap paging.
- Positions map directly to block index + offset (the text anchor).
- No JS bridge on every scroll event.
- Widget-testable.

A WebView's remaining advantage, plugin custom reader JS, doesn't matter in practice: 0 of 327 plugins in the official repository use custom JS, and 2 use custom CSS, which the user's styles override anyway.

Costs:
- Two-page spreads need our own pagination (measuring text and splitting paragraphs across columns), possibly after v1.
- Tables render as a simple scrollable grid. Ruby annotations render as "base (reading)".
- Text selection across paragraphs uses Flutter's `SelectionArea` and needs testing on each platform.

## Reading model: one continuous column across chapters

Unlike LNReader, which shows one chapter at a time with a separate page mode:

- **Infinite vertical scrolling.** Chapters are laid out one after another in a single scrolling column, with a chapter-title divider between them. You scroll from the end of one chapter straight into the next, or back into the previous one.
- **Tap paging always works.** Tapping the right side of the screen advances one screenful; tapping the left side goes back one. The center toggles the reader UI.
  - A screenful is the viewport height minus a small overlap, **snapped to a line boundary** (from Flutter's line metrics), so no line is ever cut in half or skipped.
  - Tap zones are configurable (e.g. both sides advance, for one-handed reading).
  - **Whole pages** (user, Nov 10 2026). Forward, the first line not fully shown becomes the top line. Backward, the previous page ends exactly where the current one started, with its own top line whole. After a tap-turn, anything below the page's last full line is covered in the background color: a cut line, or going back, the start of the page just left. Each tap then shows one page and nothing is read twice. Scrolling by hand removes the cover.
  - **Edges** (user, Nov 11 2026): page edges never fall inside a line. Scene breaks, images and chapter titles count as one unit each, like a line. Going back, the screen first scrolls one page up, then the top line is made whole once it's on screen (moving down less than a line): text a screen above isn't always laid out yet (around chapter changes), so measuring it there could clip the top line. Going back, the cover starts exactly where the page you left started, so nothing on or after it shows. Tested by paging forward and back across chapters at several screen sizes, chapter jumps and search results (`reader_paging_edges_test`).
  - **Remembered** (user, Nov 11 2026): whether you're tap paging is app-wide and saved (`reader.tapPaging`): a tap-turn turns it on, a real hand scroll (drag, fling, wheel; not the reader's own jumps) turns it off. While it's on, screens no tap led to (opening the reader, chapter and search jumps, a resize or fold) get the cover with the same calculation a page turn ends with: below the last full line, nothing if no line is cut. The page-turn calculations themselves are unchanged. Covered text doesn't count as visible for the read rule. Lines are measured from the laid-out text, after the scroll's final frame.
- **Setting: disable scrolling.** Swipe scrolling is turned off and only taps move the text. That gives page-turn behavior on the same continuous column, with no separate page mode to maintain.
- **Preloading:** the current chapter plus the **previous and next** chapters are kept loaded, giving the illusion of one endless text. The chapter and both neighbours are **requested together** (user, Nov 10 2026): the reader is the one place that deliberately has three requests in flight, so turning the page and crossing chapters are instant.
  - When the reader moves into the next chapter, the one after it starts loading and the chapter two behind is dropped.
  - Adding the previous chapter above the viewport, or dropping one far above, must not move the text you're reading. Flutter's scroll views handle this with a center sliver: the current chapter is the scroll origin, so content added above grows upward.
  - Preloaded chapters come from downloads when available, otherwise from the plugin. A chapter counts as opened, and is saved through the download mechanism if "Save chapters as you read" is on, only once it becomes the current chapter.
- **Controls bar:** Chapters (list and jump), Search and Settings. There are no previous/next chapter buttons (user, Nov 10 2026): scrolling already moves between chapters and the list jumps anywhere.
- **Opening at the start of a chapter** (no saved spot, a read chapter picked from the chapter list) shows its **title** at the top, then the text (user, Nov 10 2026).
- **Current chapter** = the chapter containing the top of the viewport. When it changes:
  - the header title updates
  - that chapter's `last_read_at` is stamped, so it becomes "continue reading"
  - its position anchor starts being saved
- **Read rule:** a chapter is marked read **as soon as any text of the next chapter is visible** (the next chapter's first block becoming visible). A chapter you scroll back up into is never unmarked.
- **End of the list:** after the last available chapter, an end marker with "check for new chapters".
- **Positions** are per-chapter text anchors (offset into that chapter's normalized text plus a quote, see [local data](local-data.md#positions-in-the-text-reading-progress-bookmarks-highlights-notes)). Each chapter's text is normalized on its own, so loading or dropping neighbours never changes an anchor.

## Navigating within the reader

Added at the user's request, Nov 10 2026: "revisit an old chapter to refresh, then continue where I left off".

- **Chapters** (bottom bar) opens a list of all chapters:
  - It starts at the current chapter, marked "Reading", with read chapters dimmed.
  - It has the same find-by-number-or-title search as the novel page.
  - A read chapter opens at its **start** (for a refresher). An unread one opens at its saved position.
- **Continue returns to the furthest spot read in the chapter, not where you left** (user, Nov 13 2026). A chapter's saved position only moves forward (`savePosition(forwardOnly: true)`): scrolling back up and leaving, or checking the top of the chapter, keeps the furthest spot; the time of the last visit still updates, so History is right. The one exception is a chapter whose text changed length (re-downloaded, edited), where the new spot is saved. The saved spot is also the limit for search results ("read text only"), so going back up no longer moves that limit back.
- **Resume** appears in the top bar ("Resume Ch. N") and in the chapter list while you're in a chapter before the furthest point (`LibraryDao.continueChapter`). It returns to that chapter at its saved position. Positions are per chapter and "furthest" goes by chapter order, so revisiting older chapters never moves it.

### Search

Added at the user's request, Nov 10 2026: "look for references of a specific name".

- **Search** sits in the bottom bar. The search bar appears below the text, above the keyboard, with ▲/▼ for results, a count ("3 of 12") and ✕.
- **Scope:** it searches the **loaded** chapters (the current one and its neighbours), ignoring case. Notes hidden from the text are skipped.
- **Read text only** (user, Nov 10 2026). Results past the furthest point reached aren't shown, highlighted or reachable, so there are no spoilers and jumping can't mark chapters read or move "Continue". The furthest point is the saved spot in the furthest chapter, or the current position if further, and text on screen counts as read. They're only counted: "2 of 5 · 3 unread", or "Only in unread text (3)".
- **Order:** results are numbered in reading order, and a new search starts at the first one at or after the current position. With 4 matches before and 8 after, it starts at "5 of 12" (user, Nov 10 2026). ▲/▼ move through them with **no wrapping**: they're disabled at the first and last result, since wrapping jumped across chapters confusingly.
- **Display:** every match is highlighted, the current one more strongly, in a tint of the accent color. Going to a result puts its line at the top.
- **Crossing chapters:** a result in another chapter makes that chapter current, which loads its neighbours. The search re-runs over the new set and keeps the current result.
- **Later:** a search across all downloaded chapters (a full-text index) belongs with the [reading companion](../ideas/reading-companion.md) idea.

## Wide screens and two-page spreads (proposal)

Long lines are hard to read: around 45–75 characters per line is comfortable. Landscape tablets, an unfolded Fold turned sideways, and desktop windows can be far wider than that.

- **Always:** text is a single centered column capped at a comfortable line length (about 70 characters at the current font size), with the extra width as margins. This alone handles most wide windows.
- **Two-page spreads ("book" layout):** when the window is wide enough for **two** comfortable columns, text can be laid out as an open book: two side-by-side pages per screen. Spreads still flow continuously across chapters.
  - Text flows from the bottom of the left page to the top of the right page, so each spread must be exactly one screen tall: you read the left page top to bottom, then the right page top to bottom, without scrolling. Spreads can still be **stacked vertically and scrolled**, like a PDF viewer's continuous two-page view. A free scroll position then shows the bottom of one spread and the top of the next, so scrolling **snaps to spreads**. Taps move one spread. The same rules apply: tap zones, preloading, current chapter, read when next-chapter text is visible.
  - On dual-screen devices with a physical hinge gap, the gutter aligns to the hinge (Flutter's `DisplayFeature` reports it).
- **Setting: two-page spreads = Auto (default) / Off / On.** Auto turns spreads on when the window is landscape **and** wide enough for two columns of at least ~40 characters each plus a gutter. Otherwise it uses the single capped column.

  So an unfolded Fold held upright (nearly square) stays single-column, turning it sideways switches to spreads, and a narrow desktop window stays single-column. Switching at any time keeps your place via the text anchor.

## Display options (user feedback, Nov 9 2026)

- **Chapter progress footer** (on by default): current chapter name, a thin progress line and a percentage, derived from the position anchor (`offset / length`). It updates as you scroll and as soon as a saved position is restored.
- **Colors:** a selected **preset** (Light, Sepia, Gray, Dark, Black), with optional background and text **overrides** (hue/saturation/brightness sliders and hex) and an accent (user, Nov 10 2026).
  - Resetting an override returns to the selected preset's color, and the accent resets to automatic.
  - Choosing a preset clears the overrides. The picker shows the WCAG contrast ratio and warns below 4.5:1.
- **Margins:** side margins and top/bottom margins are separate settings. Top/bottom margins shrink the window the text scrolls in (text is clipped at its edges), and tap paging and the current-position logic measure that window. Default 0. The progress footer sits below the bottom margin.
- **Fullscreen** (on by default): hides the status and navigation bars while reading. Off keeps the text inside the safe area, clear of the bars and camera cutouts, and tints the bars with the reader background.

## Layout changes

Window size changes (foldables, rotation, desktop resizing) and text-setting changes (font, size, line height, spacing, margins, column width) re-lay out the text and return to the same line:

1. The reader keeps the last top-of-viewport position (chapter, block, character offset).
2. When the column width or a text setting changes, it re-centres the column on that block (a new center sliver) and scrolls inside it to the character.

A widget test unfolds and folds the view and checks the same paragraph stays at the top.

## Chapter notes (footnotes)

Implemented (user, Nov 10 2026). The format depends on the novel, not the site. Emperor's Domination chapter 1, for example:
- **Wuxia World:** `<a href="#footnote-x">[1]</a>` links to `<div id="footnote-x">1. note ☜</div>` at the end. Numbering restarts partway (notes 1, 2, 1, 2), probably from a later edit (the fourth note mentions a renamed character); the links are by id, so the numbers are just labels. Markers keep the source's numbering (renumbering would change the text that anchors index into and drift from the site); the popup is titled just "Note".
- **AllNovelFull:** a plain `[1]` in the sentence and `[1] note` paragraphs at the end.

The cleaner (`app/lib/reader/content.dart`) recognizes both:
- **Linked notes:** a link with marker-like text ("[1]", "1", "*", "†", "¹") to a block element in the chapter. The note's back-links are dropped.
- **Inline notes:** a WordPress footnote shortcode left in the text, "[ref]note[/ref]" (any case), collapses in place to a "[note]" marker that opens it (user, Dec 11 2026). The note belongs to that spot: it isn't paired with a "[n]" marker elsewhere, and its text is taken out of the paragraph (and the normalized text), whatever the hiding setting. AllNovelFull's Emperor's Domination ch. 5100 has "[1]" with its own note at the end, and separately "…not wanting to continue. [Ref] The lore can be … necessary[/ref]".
- **Plain markers:** "[n]" pairs with the first "[n] …" paragraph after it. It also pairs with an "n. …" or "n) …" paragraph, but only in the notes area at the end of the chapter (trailing note-like paragraphs, ignoring scene breaks and headings), so a numbered list in the story never counts. AllNovelFull's Emperor's Domination ch. 4460 has `[1]` … `<hr><p>1. note ☜</p>`. A trailing back-link glyph (☜ ↩ ^) is dropped from the popup, and a rule right before hidden notes is hidden with them.
- **Watermark ids:** a paragraph that is only a long hex id (20–64 hex digits, digits and letters mixed) is dropped as junk. AllNovelFull ends Emperor's Domination chapters with one (`62e886631a93af4356fc7a46`, around ch. 5096–5100); placed after the notes, it ended the notes area, so ch. 5098's `[1]` and `[2]` weren't paired.

Markers are bold, slightly smaller and dotted-underlined, in the reader's **accent color** (user, Nov 10 2026), which search highlights also use. The accent is automatic by default: a blue suited to the background with at least 3:1 contrast. It can be customized in Display > Accent, and choosing a theme preset resets it to automatic. Tapping a marker shows the note in a popup in the reader's colors. Taps are forgiving: a tap within the marker's area plus 12 px on every side (at least 44 × 44) opens the note instead of turning the page, nearest marker first. The text layout is unchanged. The popup is at most 60% of the screen tall (520 px wide), and a longer note scrolls inside it. There's deliberately **no jump to the note**: it would show other (later) notes, and the read rule could mark the chapter read.

**Hiding** ("Hide notes shown in popups", on by default): note blocks are left out of the text only when all hold:
1. a marker refers to the note
2. the note comes after its marker
3. it's after every marker and after the last story paragraph, so it's in the trailing notes area
4. it has text besides its number

A "TL Note:" heading right before hidden notes is hidden too. Anything that fails stays visible. Hidden notes stay in the normalized text, so anchors don't depend on the setting. Progress ends at the last story line.

## Images

Decided with the user, Nov 11 2026; built the same day (`app/lib/reader/reader_image.dart`, `app/lib/novel/image_store.dart`).

- **One setting for every source, local included** (the reader's settings sheet, Behavior tab, "Images"): **Always show** / **Show a link** (tap to show) / **Hide all**. No special case for local books. Default: Always show (user, Nov 11 2026).
- **Where bytes come from.** The converter turns every image into a reference the reader understands: a web address (online) or "this entry in this volume's zip" (local). The reader asks the source for the bytes, so it doesn't care which. Online requests use the plugin's session, as covers do.
- **Space is reserved before an image loads**, so tap paging stays exact. Local: the image file's header gives the size (width and height attributes are added to the chapter HTML). Online: the `width`/`height` attributes if the site gives them, else a fixed placeholder box, redone through the same re-anchoring as a font change if the real size differs. An image never exceeds one page and counts as one unit, like a line.
- **Illustration-only EPUB documents** (no text, only images) are not chapters: their images go at the start of the next real chapter. The cover becomes the novel's cover.
- **Downloaded images are separate files, not inlined in the chapter.** The saved chapter text (gzip HTML) keeps a reference per image; the image bytes are stored once in `images/` next to `downloads/` in the app's data folder (a sibling, because the downloads cleanup treats unknown files there as stray), named by a hash of where the image came from (its address, or its place in the book) and shared between chapters. Two tables (schema v6): `saved_image` (key, size) and `chapter_image` (which saved chapter uses which image). Inlining them as base64 would bloat every chapter file, defeat sharing, and be re-parsed at each open. Deleting a chapter drops the images no other chapter uses, and the storage manager counts them. Downloading a local chapter saves its images too, so it stays complete if the folder goes away.
- **The storage manager covers images** (Settings > Downloads > Storage; user, Nov 11 2026): usage shows them as their own kind next to downloaded chapters, saved-as-read chapters, covers and the database, and counts them in each novel's total. A chapter saved as you read saves its images the same way. There is no storage limit for saved chapters (removed Nov 11 2026). "Delete read chapters", "delete auto-saved chapters" and a novel's "delete its chapters" drop their images the same way, and the startup cleanup of stray files also removes image files no chapter refers to.
- **Tapping:** the reader's tap zones are always on (left third back, right third forward, middle toggles the controls), and an image spans the width, so a tap on it must keep turning pages. The full-screen viewer (pinch to zoom) therefore opens on **long-press**. The "Show image" link in Show-a-link mode is a button and takes the tap, like a note marker.
- Images are decoded no larger than the screen, shown unchanged in dark themes, and carry no text, so position, search and progress are unaffected.

## Page-turn inputs

(User, Nov 12 2026; built.) Besides tapping the sides, a page can be turned from:

- **Android volume buttons**: up is the previous page, down the next. The activity swallows the buttons only while the reader asks for them (`yx_reader/volume_keys`, `dispatchKeyEvent` in `MainActivity`), so the volume and its panel are untouched everywhere else; holding repeats nothing. Not on computers: there is nothing to take over, and a keyboard's own volume keys stay the system's.
- **Keyboard** (on every platform; a Bluetooth page turner is a keyboard): Right, Down, Page Down and Space go on; Left, Up, Page Up and Shift+Space go back.
- **Mouse** (computers): the forward button goes on, the back button back. The wheel scrolls, by lines, as everywhere else (user, Nov 23 2026: a page per notch was too much).

**One setting turns all of them on or off**: "Shortcuts" in the reader's Behavior tab (on). Its info icon opens a list of the shortcuts, showing only the ones that exist on this platform (volume buttons on Android, mouse on computers, keyboard everywhere; `shortcutGroups`). They all do the same page turn as a tap, and **work only when the reader is fully focused**: no controls (top and bottom bars) showing, no search open, nothing opened on top (notes, sheets, dialogs). With the controls showing, the volume buttons belong to the phone again. A turn is ignored while the previous one is still moving. On a phone the mouse's back button is Android's Back, which the app cannot tell from the system Back.
