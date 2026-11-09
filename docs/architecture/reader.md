# Reader

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

- Proposed for phase 1: **WebView-based reader**, porting the behavior of `assets/reader/js` in the [reference source](../overview.md#reference-source) (scroll and page modes, in-chapter search, text removal/replace). Consider reusing that JS directly if licensing (MIT) and structure allow.
- A native Flutter text renderer is a possible later improvement, not a v1 goal (chapters are arbitrary HTML).
- Sanitize chapter HTML before rendering.

- Positions (reading progress, bookmarks, highlights, notes) are text anchors: offset into normalized text plus a surrounding quote, not a scroll percentage. Window size changes (foldables, rotation, desktop resizing) and font changes re-lay out the text and return to the anchored line. See [local data](local-data.md#reading-progress).
- Footnotes: detect references (in-page links, `<sup>` markers, `[n]` markers matched to an end-notes list) and turn them into two-way links: tap for a popup, jump to the note, and back.
