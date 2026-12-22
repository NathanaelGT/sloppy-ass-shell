# Explorer: in-memory working-set cache, inotify refresh, two-row preload

## Status

accepted

## Context

The Explorer re-read a directory and re-ran `file`/`bat` on every cursor move,
kept listings for the whole session without ever noticing a change on disk, and
let one stalled read (a 170k-entry preview) wedge the shared read queue. Moving
through a directory felt slow, and what was on screen could be stale.

## Decision

Cached data lives in memory only and is purged by navigation, not by time.
A one-step move (`l`, `h`) keeps every listing and preview the new three
columns can use: the new current and parent directories and the children of the
new current. Any other path change (`~`, `-`, bookmarks, a jump) and closing
the Explorer drop everything else. File previews are keyed by path with the
row's mtime and size, held in a 64-record LRU, so an edited file misses by
construction; the selected file's record is never evicted.

A cached listing is trusted while it is watched or while its directory mtime,
read from the parent's row, still equals the stamp taken when the read began.
One `inotifywait` process each watches the current, parent and selected child
directory (never one over 20,000 entries), so moving the cursor never interrupts
the watch on a directory that stays on screen; a directory deleted and recreated
under the same name is watched again and re-read, unless its parent was deleted
with it and both stayed away long enough to be read as missing. A watch that
cannot start is retried after a delay that doubles up to 30 s. Events are batched (250 ms settle, at
most one re-read per second per directory), re-read the directory, keep the
cursor on the same name and re-render a changed selected preview. A directory
that is cached but not watched is validated by its mtime stamp only, so a
child file edited in such a directory is noticed when the directory itself next
changes or becomes watched, not before. When such a listing becomes the watched
preview it is re-read once in the background, so changes made while it was
unwatched appear without a loading state. Symlinks are stamped with their
target's mtime and size (one `stat -L` pass per read), so previews of linked
files and listings of linked directories follow the target.

The four rows above and the four below the cursor are preloaded, direction of
travel first, together with the row the cursor would land on inside the
previewed directory (its remembered row, else the first): MIME and `bat` text
for files, listings for directories (symlinks included, validated by the
target's mtime from the link pass) of at most 2,000 entries (probed with a capped `find`), and
hidden decoded images for native formats. Reads and preview jobs run in
priority queues: the selected row first, preloads last, stale selected jobs
cancelled when the cursor moves; MIME and text jobs run in parallel, and MIME
for well-known extensions is answered without spawning a process (other text
files are recognised by `grep -I`). While the cursor moves faster than one row
per 220 ms the reach becomes 14 rows ahead and 1 behind, re-planned every
40 ms. While the pointer is over the current column, the row under it and
four rows each side are preloaded first, nearest first, re-planned 80 ms after
the pointer row changes (including when the wheel scrolls a new row under a
still pointer); a hovered preview-column row is preloaded on its own, and a click loads its preview
at once instead of after the 120 ms move debounce. When the landing row is a
directory over 5,000 entries its first rows are preloaded; first-row results
are kept per path (with their sort direction and hidden flag) and purged
with the probes, which navigation keeps for the new directory and its
children. PDFs and videos (mp4, m4v, mkv, webm, mov, avi) are previewed as a
WebP thumbnail fitted to the pane in device pixels (`services/explorer-thumb.sh`,
never enlarged; the pane shows any image smaller than itself at its own size):
a PDF's first page through `pdftoppm`, a video's embedded cover when it has
one, otherwise ffmpeg's `thumbnail` pick from 24 frames at 10 % of its length.
The files live in `/tmp/quickshell/explorer-thumbs-<pid>-<stamp>/` (tmpfs), are
deleted when their cache record is evicted, and folders left by dead shells are
removed on start; they are preloaded like any other file. A PDF's page count
comes back with page 1, and the pane scrolls through every page, one page per
pane height (a wheel notch moves one page and always rests on a page edge).
Later pages are rendered one at a time as the visible page and the two after
it come into view; their files join the PDF's cache record and go with it. Text previews read only the lines the pane
shows plus four (`head` piped through `bat`, each line cut at 400 characters,
no wrapping), and the pane's height is a whole number of lines with no
vertical padding. A plain line-number gutter sits beside the highlighted text
(so `bat` output stays unnumbered), always reserving four digits so the text
column does not shift between files or while loading (it widens only past
9,999 lines);
the wheel moves three lines per notch and always rests on a line edge; scrolling
within four lines of the end loads 100 more, re-highlighting from the top so
syntax state stays correct.

Font files (ttf, otf, ttc, woff, woff2) are a thumbnail kind of their own: a
sample sheet rendered by `magick` with the family and style from `fc-query`,
A–Z, a–z, digits and a sentence at four sizes, or three runs of the font's own
glyphs when it covers no Latin letters. A SQLite database
(`services/explorer-sqlite.sh`) lists its tables, then its views, opened with
`immutable=1` (a live database's unsaved WAL changes are not shown), each with
its record count (counted within a 3 s budget for the whole file, "…" when it
runs out) and its columns, primary-key columns in the accent color. Clicking a
table browses it in the pane (`services/ExplorerTable.qml`, SQL from
`services/ExplorerTableSql.js`): 25 rows per page through `sqlite3 -json`,
cells cut at 200 characters, blobs shown as their size, NULL distinct from
empty text, columns sized to their content up to 240 px and scrolled
sideways. A header click sorts ascending, descending, then unsorted; the
filter is a case-insensitive substring match over every non-BLOB column,
applied 300 ms after typing stops. Under 100,000 rows (and for every view)
pages are numbered and use OFFSET; at 100,000 or more, or when the count
timed out, paging moves by key (the sort column plus rowid, or the primary key
of a WITHOUT ROWID table, NULLs handled explicitly), so only previous and next
exist; previous reuses the stored key of the page before. Each query runs
under `timeout 3` and a newer one kills it; a timeout shows "Timed out". The
back button, `h` or moving the selection returns to the table list. A first
column that belongs to the primary key stays pinned at the left edge while the
grid scrolls sideways, with a hairline on its right once scrolled. A click
outside the focused filter applies it and returns the keys to the Explorer
(the click itself does nothing else, as in the other panels' editors).

`l`/`→` on a text, PDF or SQLite file (the preview must already show that
file) moves the keys into the preview; the divider before the pane turns the
accent color. Text: `j`/`k` a line, `Ctrl-d`/`Ctrl-u` half a screen,
`gg`/`G` the ends, loading the lines a jump needs first (to the counted end
under 100 KiB, otherwise one more batch per `G`). PDF: `j`/`k` a page,
`gg`/`G` the first and last. Table list: a highlighted card moved the same
way, `l`/`→`/Enter opens it; clicking a card also focuses the preview. Open
table: `j`/`k`/`Ctrl-d`/`Ctrl-u`/`gg`/`G` scroll rows, `h`/`l` move a header
cursor that the grid scrolls to reveal, `s` sorts by it (ascending,
descending, off), `[`/`]` page, `/` enters the filter. `h` steps back out
(first column → table list → file list). Esc in the filter clears it, then
returns to the table; Esc in the preview leaves it (`PanelBase.captureEscape`
routes Esc to the panel before it closes); a further Esc closes the Explorer.
`q` still closes it. Clicking a file row or any preview change leaves the
preview.

Archives (zip, jar, 7z, rar, tar, iso and gzip/bzip2/xz/zstd tars) stay file
rows in their folder but preview and open like read-only folders
(`services/ExplorerArchive.qml`). Each archive is listed once with `bsdtar
-tv` under `LC_ALL=C.UTF-8` (its escapes decoded, `./` and `..` dropped,
missing parent folders filled in, the last duplicate kept) and re-listed when
its size or modified time changes; `services/ExplorerDir.qml` serves reads,
probes and counts under an archive path from that index, never `find`. The
machine-readable mtree listing was rejected: it reads every member's data (3×
slower on a zip) and fails on any encrypted member, while `-tv` lists an
encrypted zip's names; the cost is minute-precision times. The listing is
parsed in 10 ms chunks (a 100,000-entry zip takes about 5 s to show without
freezing the shell). A header-encrypted or encrypted-content 7z shows
"Encrypted archive", an unreadable one "Cannot read archive"; neither can be
entered. A compressed tar over 256 MiB is not browsable (it shows only size
and date), archives are never preloaded, and nothing under an archive is
watched, dragged, bookmarked or given the Enter actions menu (Enter does
nothing there and on the archive itself). Selecting a file inside extracts it
alone (`bsdtar -xq`, wildcards escaped) under
`/tmp/quickshell/explorer-archive-<pid>-<stamp>/` and previews that copy like
any file; members over 256 MiB, symlinks and hardlinks show only size and
date, an encrypted member shows "Encrypted file", and an archive inside an
archive is previewed as a plain file (not browsable). A symlinked archive is
judged by its target's size. A damaged archive that bsdtar still reads in
part (a truncated zip) lists what it could read without an error. Extracted files are deleted when the
Explorer closes, and folders left by dead shells on start.

A directory over 20,000 entries is not read in full for the preview column.
Under the name sort, a directory probed over 5,000 entries first gets a
first-rows pass (`services/explorer-head.sh`): one `find` of names and types,
a 24-character prefix of the sort key in byte-locale `gawk`, `sort`, the
rows that can reach the top two viewports (prefix ties and every non-ASCII
name included), their full key in UTF-8 `gawk`, `sort`, `head`, then a `find`
stat of only those rows. A prefix cannot reorder keys, so the result equals
the full sort; computing every full key took 2.4 s on the 170,000 hash names
of `/nix/store/.links`, the prefix pass 0.7 s (0.3 s for 100,000 plain
names). It shows the opening screen in the order the full listing will
have, which then replaces it without moving the cursor off its name; for the
preview of an over-20,000 directory it is all that is read. Entering a
directory whose preview shows such first rows reuses them at once. Other sorts still wait for the full read, and over 20,000 show
a notice until entered. Read results reach the panel by a direct call instead
of a signal, whose `var` conversion of 100,000 entries cost 0.6 s. The read queue is released when a
read finishes, not when its sort does, and sort blobs are chunked below Qt's
WorkerScript string limit (a 30 M-character key blob arrived as `undefined`).

Rows show Material Icon Theme icons, vendored under `assets/material-icons/`
with its MIT licence and regenerated by `tools/material-icons/vendor.py`;
lookup is exact file name, then longest extension, then default, and folders by
name.

## Considered options

- Read the icons from the installed VS Code extension: rejected — its
  versioned path breaks on every update or removal.
- Validate every cache hit with a `stat`: rejected — an async hop on each
  cursor move defeats instant display.
- Watch every preloaded directory: rejected — one inotify watch per neighbour
  for a gain only on rarely edited directories.
- Reading the first N entries of a large directory in `readdir` order:
  rejected in ADR 0020, since it is unsorted; the first-rows pass reads every
  name and sorts outside the shell instead.

The path line ends with the selected row's info: the preview position as top
line / line count for text under 100 KiB (the text job counts the file's lines
with `gawk` in the same run), hovered preview row (else top row) / item count
for a folder, page / page count for a PDF, and the hovered (else top) or
keyboard-highlighted, hovered (else top) or open table / table count for a
SQLite database (other previews show none), then
the size (files only, "over 20,000 items" for a large folder, which has no
position), then the modified time. No creation time: GNU `find` reports none.
