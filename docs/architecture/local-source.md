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
- **Downloads and refresh mirror online sources** (user, Nov 11 2026); the only difference is that the source is the file system. A chapter's text is fetched from the EPUB instead of the network, "Download" saves its cleaned text in the app's downloads like any chapter (the EPUB itself is still never copied), and the storage manager applies the same way. A downloaded chapter stays readable if the folder goes away. Refresh is the folder check below. **Reading order of sources:** the same as online: a downloaded (or saved-as-read) chapter is read from the app's own store, never from the EPUB, so the folder isn't touched at all for it; only a chapter without a saved copy is read from the file. If a volume's file changes and is parsed again, the saved copies of that volume's chapters (and their images) are dropped, so they are read afresh from the new file, like chapters that unlock on an online source. **With automatic download on, both are fetched again by themselves** (user, Nov 11 2026): chapters that just unlocked on an online source, and chapters of a local volume whose file changed, go through the same path as new chapters (started novels only; locked ones are skipped). Unlocking is not counted as a new chapter, so it doesn't appear in the Updates tab.
- Images inside chapters wait for the inline images feature (see the roadmap); until then they show as the "Show image" placeholder.

## Checking the folder for changes

Always on, no setting: it is cheap because of a fingerprint.

- Each volume is remembered by (file name, size, modified time, SHA-256 of the content): the only fingerprint stored.
- **The first import hashes every file**, which gives each volume its baseline.
- After that, one rule for every scan, manual or automatic (user, Nov 11 2026): a scan lists the folder and compares size and modified time, and **a file is only read again if either differs**. The hash then decides: if it matches, nothing is parsed and only the stored size and time are updated (sync and copy tools change times without changing content); if it differs, that volume is parsed again. A manual refresh doesn't re-hash files that look unchanged.
- The one gap: a file edited to the same size with an unchanged modified time goes unnoticed until it changes again; in practice that essentially never happens. Hashing is about 43 MB/s in Dart (measured), so hashing everything on every scan would cost seconds per 100s of MB, against about 2 ms for a size and time check.
- **Only two signals are compared before the hash: size and modified time** (user, Nov 11 2026). Each volume stores (file name, size, modified time, SHA-256), nothing else. "Differs" means either of the two differs. A signal the platform does not report (some Android providers give no modified time) is skipped, and if it reports neither, the file is hashed. Creation and changed times are not used: Android's folder access does not report them, creation time stays the same when a file is overwritten in place, and a delete-and-recreate changes the modified time anyway.
- **New file** = a new volume; its chapters appear in the Updates tab like any new chapters. **Changed file** = that volume is parsed again, keeping progress where chapters still match. **Removed file** = its chapters and your progress are kept and the volume is marked missing, so deleting a file never loses your place.
- It runs once when a folder is chosen or changed, on a manual refresh, when you open the novel, and as part of the library update (which follows the automatic-check schedule). There is no separate "check now" button (user, Nov 11 2026). A local novel's check needs no network, so the offline rules ("skipped while offline") don't apply to it.

## Renaming `page` to `section` in the database

Decided with the user, Nov 11 2026, done first as its own step (nothing is synced yet). The `chapter.page` column becomes `chapter.section` and our own code follows; the names LNReader plugins use (`parsePage`, a chapter's `page` field, a novel's `totalPages`) stay, with the mapping where plugin data enters. The database also sorts chapters with `CAST(page AS INTEGER)` in about eight queries, a leftover from when it meant a number (every name casts to 0). `position` is already the global order of the whole list, so those queries sort by position alone, and the chapter index becomes (novel, position). Mark-previous-read spans sections (everything before the chapter by position). The side-stories-last rule is unaffected: it is not caused by the cast (Wuxia World lists "Side Stories" first, and the app moves them after the main story by changing `position` at fetch time), and sorting by section text would be worse ("Volume 10" before "Volume 2", alphabetical groups). The only effect of the cast was a corner case: chapters in no section ("1" casts to 1) beside named groups (0) would sort after the named ones whatever their position. Schema version 5, with a migration test on a real file.

## Navigation: sections and a section selector

**Terminology (user, Nov 11 2026):** the generic word is **section**. "Volume" is only right for books, and some sources split only side stories; "page" clashes with the reader's page turning, "group" with scanlation groups, "part" with split chapters. A section shows under **its own name**: "Volume 2" for an EPUB, "Side Stories", "Chapters 1-99", or "Section 3" when a source gives only a bare number. The word "section" itself appears only in the setting and in screen-reader labels. Internally a section is the chapter's `section`.

**Why a selector, not one mixed list:** chapter numbers repeat in every volume, which makes jumping ambiguous.

- The novel screen shows **one section at a time**, with a selector ("Volume 2 of 12"). Jump to chapter and its search work inside the selected section, so numbers never collide. If nothing matches there, it offers to search the other sections too, so grouping never makes a chapter unreachable.
- Sections are ordered by where their first chapter sits in the list, so a "Side Stories" section can't come before chapter 1 and needs no special ordering.
- **Names:** a section's own name; bare numbers become "Section 1", "Section 2". A chapter the source put in no section is stored as "1" and so shows as "Section 1", even beside named ones such as "Side Stories": one rule, no special case (user, Nov 11 2026).
- The section that opens is the one holding the continue chapter, else the first. A section picked during a visit stays until you leave; nothing is remembered (the last used section isn't tracked). Continue and Resume still work across the whole novel and switch the selector.
- **Reader:** the continuous column ends at the end of a section with an **end-of-section card**, "End of Volume 1 · Continue to Volume 2" (when there is one). One tap opens the next section's first chapter. Volumes are usually standalone, with their own prologue and epilogue, so this is the boundary the book already has.
- **The end card depends on where it is:** between sections, "End of Volume 1 · Continue to Volume 2" with a button. At the end of the last section of an online novel: ongoing, "You're all caught up"; completed, "The End"; any other status, the status itself ("On hiatus"); unknown, "No more chapters yet". A local novel's last volume says only "End of Volume 12". No refresh hints or buttons.
- **Start of a section:** the top of the column has a matching card, "Start of Volume 2 · Back to Volume 1". It opens the previous section's last chapter at its saved position, which is usually near the end because you read through it.
- **Downloads:** the Download menu stays scoped to the whole novel, grouped or not (user, Nov 11 2026); there are no per-section download actions.
- The end-of-section card counts as the trigger that marks the section's last chapter read (a chapter is otherwise read when the next chapter's text shows). The last chapter of a novel has the same gap today (its end marker marks nothing); fix both together.
- Outside the list (reader title, History, Updates, notifications) chapters of a grouped novel show their section, "Volume 2 · Chapter 3", because a bare "Chapter 3" is ambiguous there.

### The setting

- **Local novels are always grouped**: they are volumes by definition.
- **Online sources** are grouped only if you ask. A global setting, worded to make clear it is for online sources only, sets the default (off): *Settings > Chapter list > "Group chapters by section (online sources)"*, with the explanation "For online sources that split their chapters into sections, such as volumes or side stories. Local books are always grouped. You can change it for one novel when editing it."
- **Per novel:** on the **Edit novel** screen, "Group by section": Follow default, On or Off. Shown only for online novels with two or more sections (local novels are always grouped). It overrides the default, so one novel with real volumes can be grouped while a 4,000-chapter list split into chunks of 50 stays flat. Stored in `novel_setting`.
- **Indicator:** an icon in the chapter list's "N chapters" row shows whether the novel is grouped; only online novels that have sections show it. It is **not tappable**: everything is edited on the Edit screen (the categories line in the header is just text too).
- With grouping off, online novels look exactly as they do today.

## Seeing the original files

(User, Nov 11 2026; replaces the earlier idea of handing files to other apps, so no `docman` or `url_launcher`.) Two different screens, each where an online source has "Open in browser":

- **The Local source's web view (Browse > Local):** where an online source's list screen opens the site in the in-app web view, Local opens a read-only **file navigator** at the Local folder. It lists everything in the folders, including files that have nothing to do with any novel (covers, notes, other formats). You move down into subfolders and back up as far as the Local folder, never above it, and see each file's name, size and modified date. Files are not opened from here. It also shows what the chapter list can't, such as a volume file that is missing or has changed.
- **A novel's ⋮ menu > View original:** replaces "Open in browser". It opens the EPUB of the volume (section) selected on the novel screen in the in-app WebView, at the start of the book.
- **A chapter's long-press menu > View original:** opens the EPUB that chapter is in, in the in-app WebView, at the chapter's own document.

In both "View original" cases the app reads the documents from the zip and puts their stylesheets and images inline, so the WebView shows the publisher's formatting and illustrations (also a way to see illustrations before inline images exist). Previous and next buttons move through the book's reading order. A chapter's path already holds the volume's file name and its place in the file, so the file is found by listing its folder.

Built (Nov 11-12 2026): `local_files_screen.dart` (the navigator; Browse > Local's web-view button, labelled "Files"; Back goes up a folder at a time) and `epub_viewer_screen.dart` (View original). View original loads the page from a small server on this device (`epub_server.dart`: HTTP on 127.0.0.1, a random port and a random first path segment, GET only, serving the book's entries straight from the zip), so a page's own stylesheets, fonts, images and links work as the publisher made them, with no size limit. The first version inlined everything into one string; Android's web view cannot load pages that big, so pictures went missing. The server adds only a viewport tag and `img{max-width:100%;height:auto}` (books made for a fixed page often say `height: 100%`, which stretched the pictures). JavaScript is off, only the book's own addresses may load, and the server stops when the screen closes. Android allows plain HTTP to 127.0.0.1 only (`network_security_config.xml`); macOS and iOS would need their own local-network settings. Previous and next move through the reading order and the counter follows the book's own links. The novel menu's View original opens the first document of the selected section's volume (taken from that section's first chapter path); a chapter's opens the document holding it.

## Where it is set up

(User, Nov 11 2026; replaces the earlier idea of a Settings entry.) There is **no Local setting**. Local is a built-in record at the top of **Browse > Repositories**, and the folder is set there:

- **Disabled by default**, with no folder. Trying to enable it opens the folder picker; if you cancel it stays disabled. Enabling is only possible with a folder.
- **Enabled with a folder:** "Local" shows up under **Browse > Sources** like an installed plugin, with the folder's path under it for reference. Opening it lists the subfolders, one per novel, and you add them to the library from there. Searching inside Local filters that list by name, and the global search (library first, then all sources) includes Local, so its novels show up like any other source's.
- **Turning it off** hides the source and keeps the folder, so turning it on again needs no picker. Library entries and progress are kept; their chapters can't be opened until it is back on, like a source that is switched off.
- **Deleting the record** forgets the folder and disables it again. Nothing is deleted from the folder, the library or progress.
- Choosing a folder runs the first scan, which hashes every file (see above).

How it is wired: while Local is on it has an `installed_plugin` row with the reserved id `local` (no code), so Installed, the library, global search and "source not installed" all treat it like any source. Source calls go through a small router (`SourceCalls`): the id `local` goes to the Dart Local source, everything else to the plugin host. Turning it off or deleting the record removes that row; the novels stay, unopenable until it is back, like a source that is switched off.

The picker is written once, reached from the enable switch. Local is not a real repository (no URL, no plugin index), only a row that behaves like one in the list; it lives next to the repository records in storage (a setting for the path and enabled flag, no repository row needed).

## Android folder access

Android 11 and later restrict reading arbitrary folders. The app asks for the parent folder, when Local is enabled, through Android's folder picker and keeps that permission (a document-tree URI), then lists, reads and compares files through it. A plain path picker isn't enough. A package that supports document trees has to be chosen and can only be properly tested on a device. Windows and Linux use plain file access with a folder-picker package. **Packages (compared Nov 11 2026):** Android uses `saf_util` (folder picker with a lasting permission, listing with name, size and modified time) and `saf_stream` (reads by URI, including byte ranges, so a zip's index and one chapter can be read without loading the whole book). `docman` and `saf` are older or less direct; `shared_storage` is discontinued. All of it sits behind one small interface (pick, list, stat, read a range), so the scan and reader don't know the platform.

**macOS and iOS (later; iOS is only nice to have):** a sandboxed app can only reach a chosen folder again after a restart through a *security-scoped bookmark* saved when the folder was picked. `macos_secure_bookmarks` covers macOS; no package covers iOS, so it would be a small native piece (the folder picker, saving the bookmark, opening it before each read), and iCloud files not yet downloaded need a download step first. Not started; the interface above is what it would implement.

## How a remote source looks: Atsumaru (checked Nov 11 2026)

Overlord on Atsumaru (`atsu.moe`, JSON API: `/api/manga/page`, `/api/manga/allChapters`):

- The API has **no volume field**. Chapters carry a running number across the whole series (1 to 143) and a title; the volume is only in the title text ("Chapter 3: Vol1 C3 Battle of Carne Village", "Chapter 143: Vol 16 Epilogue"). A pattern on the title finds the volume for 168 of 173 entries.
- There are **two scanlation groups with different layouts**: NovelBuddy (173 entries, global numbering, volume in the title) and Red (137 entries, "Chapter 1…" then "Volume 14: 4 - Well-Prepared Traps (Part 9)" with fractional numbers). The plugin shows only one of them (NovelBuddy).
- **Split chapters share a number** (142.2.1 to 142.2.3 all 142.2; 142.3.1 to 142.3.4 all 142.3), and the plugin keeps one entry per number, so **5 parts are dropped** (the story text of "Vol 16 Chapter 5: Kill Steal"). A plugin bug, reported upstream as a fix to `plugins/english/atsumaru.ts` in the LNReader plugins repo (version 1.0.2): sort by number then the site's own `index`, and drop only exact duplicates (same number and title). Verified offline against the site's real replies: 173 chapters instead of 168.
- So for remote sources, sections can only be guessed from titles. Grouping online sources is opt-in (the setting above) and uses the sections the source itself provides; a "section from title" pattern per source could come later.
- Note: from the build sandbox, the app's HTTP client gets a 403 from this site while curl gets 200 with identical headers (curl speaks HTTP/2; the app's client only HTTP/1.1). It fits the Cloudflare fingerprint behavior described in [web view](webview.md#cloudflare-solver-byparr).

## Reading EPUBs (built, Nov 11 2026)

`app/lib/local/`: `zip_reader.dart` (a zip read through ranged reads: the end-of-file index, then only the wanted entry; stored and deflated entries, no ZIP64 or encryption), `epub.dart` (container, package file, nav document or NCX, chapters), `local_source.dart` (the source).

- **Volume = file.** A volume's section name is its file name without `.epub` (the user owns file names; the book's own title is often long). Volume order: the books' series positions when every volume gives one, else file names in natural order. Non-EPUB files and subfolders are ignored; a damaged EPUB is skipped without hiding the others (an error only if none is readable).
- **Chapters come from the table of contents** (EPUB 3 nav, else EPUB 2 NCX; leaves, and a parent only if it has a target of its own). Several chapters in one document are cut at their fragment ids; a chapter over several documents is joined up to the next entry; with no usable table of contents each document is a chapter titled by its heading or "Part N". Documents not listed before the first entry (copyright, title pages) are not chapters.
- **Front and back matter is not read as chapters** (checked against two real books, Nov 12 2026: *The Beginning After the End* v9 and *Mushoku Tensei* vol. 1). A table-of-contents entry is dropped when its title is boilerplate (Contents, Table of Contents (Page), Title Page, Half-title, Copyright(s) (and Credits), Credits, Color Inserts/Illustrations/Plates, Newsletter, "Also by …", "Other books by …", Cover, Insert), or when it has under 60 characters of text at the start or end of the book (a title page, a half-title); a short chapter in the middle is kept. If that would leave nothing, every page with text is kept. The pictures of dropped pages that are only pictures (colour inserts, plates) go to the start of the next chapter, or the end of the last, and the pictures of dropped text pages (newsletter, ads) are not carried. The documents are still there in View original and Files.
- **A title the book repeats at the top of a chapter is dropped** (`322` and `Echoes and Accusations` in two blocks, or `Chapter 1:<br>Is This Another World?`), because the reader shows the chapter's title itself; only when the first one to three lines add up to the table-of-contents title and something else follows.
- **Text-free chapters are not chapters** (illustration pages, plates, a cover page): their images go to the start of the next chapter, or the end of the last one; the cover image (as the book names it) is left out of the text and becomes the novel's cover (the first volume that has one). Images are references `epub-image:<folder>/<file>.epub|<path in the zip>`, read from the book by the image store and shown like any image (reader plan).
- **A chapter's path** is `<novel folder>/<file>.epub|<its first document and fragment>`, so it survives a rescan while the book is unchanged; if the file changes so that place is gone, opening it says so.
- **A local novel** is always grouped by volume (with two or more volumes), its volumes are never reordered by the side-stories rule, its Edit screen has no grouping choice, and its last chapter's end card just says "End of <volume>".
- **The check for changes is built** (`local_volume` table, schema v7, one row per volume: file name, size, modified time, SHA-256, the parsed book as JSON, missing flag). A refresh lists the folder; a volume whose size and modified time match its row is not opened at all and its chapters come from the row; if either differs it is hashed, and if the hash matches only the size and time are updated; otherwise it is parsed again and reported as changed. A signal the folder doesn't give is skipped (for a size nobody gave, the length is counted while hashing); with neither, the file is hashed on every read. A new file is a new volume; a file that has gone keeps its row and its chapters (marked missing), and opening one of its chapters says the file isn't there; the same file coming back clears the flag. A file that can't be read now (half copied, damaged) keeps what was known of it. Reading a chapter opens the zip's index and the chapter, using the saved structure, and re-checks the file first.
- **Progress follows chapters that moved** (user, Nov 11 2026). Reading state, bookmarks, saved copies (and their images) and Updates entries are keyed by chapter path, which holds the file name and the chapter's place in the file, so two things would otherwise lose them. *A renamed file:* a new file whose SHA-256 equals a volume that has gone is that volume: its row is replaced, nothing is listed twice, and each chapter's progress moves to the new file name (the content is unchanged, so saved copies stay). *A book rebuilt* (re-exported with other internal names): old chapters whose place vanished are matched to the new ones by identical title (repeated titles pair up in order), else by position when the same number are left on both sides, and their progress moves (saved copies are dropped, the text may differ). Anything unmatched keeps its progress, detached and hidden, as for any removed chapter. Moved chapters are not counted as new chapters. One step in storage, `LibraryDao.remapChapterPaths`, shared with the planned source migration. **Online sources:** a chapter's path is its URL; if a site changes URLs, progress waits for source migration.
- **Changed volumes:** the app drops the saved chapters of a changed volume (and their images) and, with automatic download on, fetches them again (started library novels). A local novel is refreshed every time it is opened, and in the library update even offline, where only local novels are checked and the check isn't recorded as done for the online ones.
- **Reading a big book does not freeze the screen** (found on a phone, Nov 12 2026): opening a book reads its documents on the main isolate (input and output only) and works out the chapters in another isolate (`Isolate.run`), where every page is parsed once and pieces are cut from copies. The hash is fed in slices of 256 KB with a turn of the event loop between them. Sizes of pictures are read from the first 128 KB of each (`ZipReader.readPrefix`), not the whole picture. Chapter pictures of a boundary page are counted from the cut piece only (they were counted twice before).
- A parsed book's zip is kept in memory (the last four) so reading chapters of one doesn't reopen it.

## Build order and open items

1. **Sections in the app:** the setting and per-novel switch, the section selector on the novel screen, section-aware jump, the end-of-section card, section names outside the list, the read marking at section and novel ends. Needs nothing from EPUBs; can be tested with fake multi-section data. Each part is reviewed with the user before it is built.
2. **Local source:** the parent-folder setting, Browse > Local, the fingerprint scan.
3. **EPUB reading:** zip, package file and table of contents (Dart `archive` and `xml`), nav document and NCX, books with several chapters per file or one chapter over several files, front matter and illustration pages. Tested with EPUBs generated in the tests, and real ones on a device.

Rough size: items 1 and 3 are 2 to 4 days each, item 2 a day or two plus the device-only folder-access risk.

Open: exporting novels as EPUB (one per volume?) is separate and later.
