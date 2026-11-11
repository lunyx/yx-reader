# Local source: novels from a folder of EPUBs

> **Status:** planned, not built. Decided with the user, Nov 11 2026 (the build order and the open items are at the end).

## Goal

Read books you already have as EPUB files, with the same library, progress, categories, search and reader as web novels. A series with many volumes is **one novel with volumes**, not one novel per volume.

## Model

- **The local repository** is one **parent folder** the app is given access to once (Settings). It is a built-in source, "Local".
- **One subfolder = one novel.** Browse > Local lists the subfolders; adding one to the library works like any source.
- **One `.epub` in a subfolder = one volume.** Its chapters get the volume as their `page` (the chapter column that already exists).
- Volume order: the EPUB's series index (calibre `series_index`, EPUB 3 `group-position`) when present, else the file names in natural order (`Vol 2` before `Vol 10`).
- Title and cover come from the folder name and the first volume; the Edit novel screen can override them.

## Files are read where they are

**Nothing is copied or extracted** (user decision). The database keeps only metadata: each chapter's name, order and volume, and a path made of the volume's file name and the chapter's place inside it. A chapter's text is read from the EPUB (a zip) when it's opened, then goes through the same cleaning as any chapter.

- A chapter's identity is (volume file, place in the file), so a rescan keeps read marks and positions.
- If the folder isn't available (storage removed, access revoked) chapters say so instead of failing oddly. Nothing is lost: the library entry, progress and history stay.
- Reading is offline by nature. Downloads, the storage manager and the saved-chapter limit don't apply.
- Images inside chapters wait for the inline images feature (see the roadmap); until then they show as the "Show image" placeholder.

## Checking the folder for changes

Always on, no setting: it is cheap because of a fingerprint.

- Each volume is remembered by (file name, size, modified time, SHA-256 of the content).
- A scan lists the folder and compares size and modified time. Nothing is read for files that match.
- A file whose size or time differs is hashed; only if the hash differs is it parsed again (copying or syncing tools change times without changing content).
- **New file** = a new volume; its chapters appear in the Updates tab like any new chapters. **Changed file** = that volume is parsed again, keeping progress where chapters still match. **Removed file** = its chapters and your progress are kept and the volume is marked missing, so deleting a file never loses your place.
- It runs on a manual refresh, when you open the novel, and as part of the library update. A local novel's check needs no network, so the offline rules ("skipped while offline") don't apply to it.

## Navigation: a volume selector

(Chosen over one mixed list because chapter numbers repeat in every volume, which makes jumping ambiguous.)

- The novel screen shows **one volume at a time**, with a selector ("Volume 2 of 12"). Jump to chapter and its search work inside the selected volume, so numbers never collide, and a "Side Stories" volume needs no special ordering.
- It opens on the volume holding the continue chapter, or the first; the choice is remembered per novel. Continue and Resume still work across the whole novel and switch the selector.
- **Reader:** the continuous column ends at the end of a volume with an **end-of-volume card**, "End of Volume 1 · Continue to Volume 2" (when there is one). One tap opens the next volume's first chapter. Volumes are usually standalone, with their own prologue and epilogue, so this is the boundary the book already has.
- The end-of-volume card counts as the trigger that marks the volume's last chapter read (a chapter is otherwise read when the next chapter's text shows). The last chapter of a novel has the same gap today (its end marker marks nothing); fix both together.
- Outside the list (reader title, History, Updates, notifications) chapters show the volume, "Volume 2 · Chapter 3", because a bare "Chapter 3" is ambiguous there.
- **Web sources keep their flat chapter list.** Several sources use pages only to split a huge list (a 4,000-chapter novel in chunks), and a selector would make "jump to chapter 3000" harder. A per-novel "group by volume" switch could come later.

## Android folder access

Android 11 and later restrict reading arbitrary folders. The app asks for the parent folder through Android's folder picker and keeps that permission (a document-tree URI), then lists, reads and compares files through it. A plain path picker isn't enough. A package that supports document trees has to be chosen and can only be properly tested on a device. Windows, Linux and macOS use plain file access.

## How a remote source looks: Atsumaru (checked Nov 11 2026)

Overlord on Atsumaru (`atsu.moe`, JSON API: `/api/manga/page`, `/api/manga/allChapters`):

- The API has **no volume field**. Chapters carry a running number across the whole series (1 to 143) and a title; the volume is only in the title text ("Chapter 3: Vol1 C3 Battle of Carne Village", "Chapter 143: Vol 16 Epilogue"). A pattern on the title finds the volume for 168 of 173 entries.
- There are **two scanlation groups with different layouts**: NovelBuddy (173 entries, global numbering, volume in the title) and Red (137 entries, "Chapter 1…" then "Volume 14: 4 - Well-Prepared Traps (Part 9)" with fractional numbers). The plugin shows only one of them (NovelBuddy).
- **Split chapters share a number** (142.2.1 to 142.2.3 all 142.2; 142.3.1 to 142.3.4 all 142.3), and the plugin keeps one entry per number, so **5 parts are dropped** (the story text of "Vol 16 Chapter 5: Kill Steal"). A plugin bug, reported upstream as a fix to `plugins/english/atsumaru.ts` in the LNReader plugins repo (version 1.0.2): sort by number then the site's own `index`, and drop only exact duplicates (same number and title). Verified offline against the site's real replies: 173 chapters instead of 168.
- So for remote sources, volumes could only be guessed from titles. Don't group them automatically; if wanted, make it an opt-in "volume from title" pattern per source.
- Note: from the build sandbox, the app's HTTP client gets a 403 from this site while curl gets 200 with identical headers (curl speaks HTTP/2; the app's client only HTTP/1.1). It fits the Cloudflare fingerprint behavior described in [web view](webview.md#cloudflare-solver-byparr).

## Build order and open items

1. **Volume support in the app:** selector on the novel screen, volume-aware jump, end-of-volume card, volume names outside the list, the read marking at volume and novel ends. Needs nothing from EPUBs; can be tested with fake multi-volume data.
2. **Local source:** the parent-folder setting, Browse > Local, the fingerprint scan.
3. **EPUB reading:** zip, package file and table of contents (Dart `archive` and `xml`), nav document and NCX, books with several chapters per file or one chapter over several files, front matter and illustration pages. Tested with EPUBs generated in the tests, and real ones on a device.

Rough size: items 1 and 3 are 2 to 4 days each, item 2 a day or two plus the device-only folder-access risk.

Open: which Android folder-access package; how to treat EPUB front matter (cover page, copyright, illustrations) as chapters or skip them; exporting novels as EPUB (one per volume?) is separate and later.
