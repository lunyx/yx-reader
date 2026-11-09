# Reader

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

- Proposed for phase 1: **WebView-based reader**, porting the behavior of `assets/reader/js` in the [reference source](../overview.md#reference-source) (scroll and page modes, in-chapter search, text removal/replace). Consider reusing that JS directly if licensing (MIT) and structure allow.
- A native Flutter text renderer is a possible later improvement, not a v1 goal (chapters are arbitrary HTML).
- Sanitize chapter HTML before rendering.

- Position is tracked as a text anchor (paragraph + character offset), not a scroll percentage. Window size changes (foldables, rotation, desktop resizing) and font changes re-lay out the text and return to the anchored line. See [local data](local-data.md#reading-progress).
