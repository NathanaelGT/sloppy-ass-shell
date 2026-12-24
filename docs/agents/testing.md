# Testing with the driver

Use these seams in the sandbox first (`docs/agents/sandbox.md`), where `q` calls
them and nothing needs announcing. The warnings below apply to the real desktop.

Per-panel seam reference. The general rules — screens, announce-first for
audible/destructive actions, reload discipline, snapshot/restore, the
input-injection fallback — live in `AGENTS.md`.

## Capture and geometry

- Capture with the driver, not full `grim`: `test panelRect <name>` /
  `test barRect` return screen-absolute geometry; `test shotPanel` /
  `test shotBar` write a tight crop to `/tmp/quickshell/test-shot-N.png` —
  poll `test shotPoll` until `done:true` (one `Process`, no blind sleep).
- Snapshot `audio-aliases.json` AND `audio-pins.json` before
  `commit`/`pinDevice`/`pinApp` tests; restore aliases by re-committing the
  original text and pins by toggling back. Snapshot default sink
  (`test currentDevice`) and volumes before audible/routing tests
  (`routeStream`, `defaultDevice`, `wpctl`); restore after.

## OSD

`test osdShow` shows the volume OSD on the focused screen; `test osdShowOn
<screen>` targets a screen explicitly (overriding a held pin) and reports
`focused`, `pin` and `target`; `test osdState <screen>` dumps that popup's
shown/exiting/slide/mask state plus the global pin and visibility. Assert on
`shown`/`windowVisible`/`pin`; brightness changes target the affected screen
(eDP-1 internal, the first DDC display external) per ADR-0025.

## Volume

`test deviceNames` → `test editorRect`,
`beginName`/`setDraft`/`dispatch`/`commit`/`cancelEdit`, reading back
`volumeState` (`dispatch` returns `idle`/`cancelled`/`passthrough`);
`toggleSection`/`toggleApp`/`pinDevice`/`defaultDevice` mirror the
chevron/button handlers (`pinApp` pins a whole app,
`routeStream <app> <index> <target|Default>` routes audibly — announce
first); mute has no seam — audible side effects. `test appRows <app>` dumps
row keys/labels/pins for deterministic assertions without screenshots.

## Wifi

`test wifiState` (pending/show/confirm/sections/networks, no cursor or focus
effects); `wifiBeginPass <name>`/`wifiSetPass`/`wifiPassEcho`/`wifiShowToggle`/
`wifiPassRect` drive the inline password without typing;
`wifiSectionToggle`/`wifiSectionSet` mirror the chevrons;
`wifiForgetAsk`/`wifiForgetCancel` stage and drop the confirm strip. Live
ammo: `wifiPassSubmit` attempts a real join, `wifiForgetConfirm` really
forgets (reconnect by hand afterwards) — announce first. Scan card:
`wifiScanOpen`/`wifiScanClose` are idempotent open/close,
`wifiScanState` reads {open, phase, status, frame, lastPayload, decoded,
target} — phase is scanning/connecting/unavailable/missing/error;
`wifiScanDecode <file>` decodes a fixture image through the tool's one-shot
mode (decode only — the readout lands in `wifiScanState.decoded`),
`wifiScanJoin` joins the last decoded payload (real join — failure paths
only for agents), `wifiScanPaste` mirrors the paste button (real join).
`tools/qrscan` needs `bun install` once; with the camera held elsewhere the
card reports "Camera unavailable" after ~4 s, without Bun "Decoder missing".

## Devices

`test devicesState` dumps every row (key, name, type, battery, driver actions
with active/busy, status, detail) plus `lowBattery`, `editing`, and
`dropActive`/`dropKey`/`dropZone` (drag highlight, the card under the drag,
and the link-target half under it);
`test devicesRefresh` re-runs every Driver's status read, as hovering the bar
Devices button and opening the panel do; the REDMI read is skipped while the
last known mode is under 5 s old (wait it out to force one).
`test devicesAction <key> <action>` runs a Driver action for real:
the REDMI modes (`off`/`anc`/`transparency`) are audible — announce first and
restore the mode read from `devicesState` afterwards; a phone's `ring` really
rings it — never without the user's go-ahead; the Sades `rate:<ms>` and
`stage:<i>` write the mouse's flash — restore the values from `devicesState`.
`test devicesEdit <key> stage:<i> <dpi>` sets one DPI stage value the same way
right-click editing does. Rename has no seam.
A phone's `detail` is its route (`LAN`, `Tailscale direct`, `Tailscale
relay`); its `send` action only opens the Explorer; its `files` action
mounts the phone (`services/phone-mount.sh`, also run per scan for every
reachable phone) and reveals `~/Phones/<name>/Internal` in the Explorer, or
sets the card status to "Mount failed".
`test headphonePark lock|screen` / `test headphoneRestore lock|screen` drive
`services/HeadphonePark.qml` without a real lock or DPMS (audible: announce
first); `test headphoneParkState` shows `trigger`, `parkedMode`, `parkStep`
and the driver `mode`. A received file is
announced by `services/PhoneShares.qml`, which watches KDE Connect's
`shareReceived` signal; fake one without the phone with `busctl --user emit
/modules/kdeconnect/devices/<id>/share org.kde.kdeconnect.device.share
shareReceived s "file://<percent-encoded path>"`, then `test bannerInvoke
action1` for Show in Explorer (`action0` Open launches the default app).
Drag and drop: a drag carrying URLs over the bar Devices button opens the
panel and outlines every card whose Driver has `drop` (phones); the card
under the drag is tinted; a drop there sends. A drag of only http(s) links
splits every phone card into the Driver's `linkTargets` halves (Open |
WhatsApp), and the half under the drop picks the target.
`test devicesDrop <key> <url> <imageName> <linkTarget>` runs the drop
without a drag (REAL send; `linkTarget` `whatsapp` opens WhatsApp's chat
picker on the phone with the link typed in, empty or `open` keeps the default): a `file://` URL or path
is sent as a file, an `http(s)` URL with a non-empty `imageName` is
downloaded to `$XDG_RUNTIME_DIR/quickshell-phone-send/` (copies older than an
hour are pruned on the next image) and the file sent, any other URL is
shared as a link (opens on the phone). Real drags need `dotool` with a press
on a Zen element, a glide onto the button, a ~1.5 s hold, a glide onto the
card, then the release, all piped into ONE `dotool` process (each run's
exit releases the button, turning the press into a click) (evidence and
injector: `~/agent/quickshell/261216-1726-external-drop/`,
`~/agent/quickshell/261216-1820-image-drop/`); Zen will not drag a
`file://` link out of an `http://` page, so serve the file fixture as a
`file://` page. For an image drag, use an image inside a link: the drop's
URL list is then the link and only `-promise-url` is the image. For a
`blob:` image, load it with `URL.createObjectURL` in the fixture page; the
drop writes the drag's `image/png` bytes to the temp folder (the
`devicesDrop` seam cannot carry bytes, so this needs a real drag). The
drag-reveal of the auto-hidden bar only exists off eDP-1; to test it there,
temporarily set `autoHide: true` in `bar/Bar.qml`, drag to y=1, and revert.

## Battery process list

`test procRows` dumps the rows (kind/key/name/count); `test procFilter <text>`
sets the process filter through the real input path (idempotent, empty string
clears — read back with `procRows`); `test procMenu <row>` opens the
right-click context menu for a row, `test procMenuState` reads it back,
`test procMenuInvoke <index>` clicks an entry (dangerous ones arm first and
return `armed`, the second invoke executes — kills are real),
`test procMenuClose` drops it.
`test memPage <0|1>` sets the Memory card substat page (0 swap, 1 tmpfs;
idempotent, mirrors the card's right-click; reopening resets to 0).

## Music

`test musicState` dumps player+queue state; `test musicTab <0|1>` switches
tabs; `test musicCmd <toggle|play|pause|next|prev|...>` drives transport.
Folder tab (drill-down): `test folderState` (path, search, pending,
breadcrumb, meta, typed rows) is the deterministic read;
`test folderNavigate <path|pinned|favorites|back>` enters/leaves;
`test folderSearch <query>` runs the subtree search immediately (poll
`folderState` until `pending:false`); `test folderRowRect <index>` aims at a
row. None of these move the cursor or touch playback — row play and
double-click have no driver seam and are audible.

## Explorer

Opens at `~/dev`; one `find` pass per directory, sorted in JS, rendered as a
virtualized visible-row slice. The directory engine behind these seams — the read
queue, chunked parse, `/etc/passwd` + `/etc/group` + `/proc/self/status` maps, the
bounded `stat -L` link pass and the visible-count queue — is
`services/ExplorerDir.qml`; the panel keeps its cache, sort and staleness policy.
The preview engine (MIME probing, `bat` text, PDF/video WebP thumbnails, the
`magick` PNG fallback and its temp file) is `services/ExplorerPreview.qml`.
Symlinks are followed for classification
(`find -H` on the starting point, `%Y` for each child's target type), so a
symlink to a directory counts as a directory; `explorerState` reports the
selected row's `selectedIsLink`, `selectedBroken`, `selectedUnreadable` and
`selectedLinkTarget`. Readability uses the applicable POSIX class: owner bits
when the row UID matches, else group bits when the shell's group list (`Gid:`
plus supplementary `Groups:` in `/proc/self/status`) contains the row GID, else
other bits; a directory needs `r+x`, and root is always readable. For symlink
rows the target's mode/uid/gid come from one bounded `stat -L` pass over only
the links whose target is a directory (run only when the listing contains such
links, chunked at 1000 paths), so an unreadable target is dimmed and
refused like a real unreadable directory; POSIX ACLs are still ignored (known
limit). `test explorerEnter` on a dimmed or broken row returns false without
changing `path` or `selection`; assert both before and after. The preview reports
`previewReason` (`permission-denied` for the cheap readability rejection or a
`find` denial, `timed-out` for a read or probe stopped after 15 s, `target-missing` /
`symlink-loop` for a broken link) alongside
`previewError`. `explorerState` also adds `slowRead`/`spinnerVisible` for the
current read, `parentSlow`/`parentSpinnerVisible` for the parent column and
`previewSlow`/`previewSpinnerVisible` for the preview column; each 150 ms timer
only marks its own read slow, so a fast fixture reports `readMs < 150` with
every flag false. `readMs` times the `find` process only; `buildMs` and `sortMs`
time the chunked JS build and the sort that follow it, which dominate the cost
for `/nix/store`. `/nix/store` (76k entries, seconds here) is the slow fixture —
capture while `spinnerVisible:true`.
`test explorerState` dumps open/path, selection
index and name, entry count, `readMs` for the last read, the parent/preview
paths and counts, the visible row window and names, the `hidden` flag, the
`previousPath` slot, `motionPending`, `dragActive` (true only while a row drag
is in flight), the per-directory `cursorMemory` dump and
`viewportRows`; `test explorerMove <delta>` moves the cursor, `test
explorerSelect <name>` selects a row by name (idempotent, for ending a
fast-move test on a known row), `test explorerEnter` / `test explorerLeave`
mirror `l` / `h` (poll `explorerState` until `loading:false` afterwards), `test
explorerScrollEnd` jumps the current column to its last rows, and `test
explorerNavigate <path>` loads any absolute directory (testing `~/dev` is the
open default). `explorerState` also reports the preview: `previewKind`
(`dir`/`text`/`image`/`meta`), `previewTarget` (the selected path the preview
belongs to), `previewMime`, `previewLineCount`, `previewError` and
`previewImageState`/`previewImageSource`, plus the directory preview's
`previewPath`/`previewCount`. Text previews add `previewLineLimit` (lines
requested so far), `textVisibleLines`, `textLineHeight`, `textBodyHeight` and
`textContentY` (a multiple of `textLineHeight` at rest; a wheel notch is
three lines). `selectedInfo` is the path line's info text and `previewTotalLines` the
counted line total (-1 when not counted). PDFs add `previewPages`, `previewPagesLoaded` and
`scrolls.pages` (a multiple of the pane height at rest); there is no scroll seam, so drive lazy loading with a `dotool`
`mouseto` then `wheel` in one session (a wheel before any pointer motion is
dropped). An image Qt cannot decode is
converted once with `magick` into
`/tmp/quickshell/explorer-preview-<pid>-<screen>.png` and re-loaded: poll
`previewImageState` through `converting` to `ready` and assert
`previewImageSource:"converted"` (native decodes report `native`). A failed
conversion ends in the metadata view with `previewImageState:"error"`,
`previewReason:"image-unsupported"` and no temp PNG; moving the selection or
closing the panel deletes the temp file.
SQLite: `previewKind:"sqlite"` adds `previewTables` (`type`, `name`, `count`,
-1 when not counted, `withoutRowid`, `columns` with `name`/`pk`/`type`),
`tableHover` and `scrolls.tables`. `test explorerTableOpen <name>` mirrors a
click on a table card, `test explorerTableSort <column>` a header click (asc,
desc, off), `test explorerTablePage <page>` a pager click (0-based; in key
mode only pages already visited or the next one), and `test
explorerTableFilter <text>` sets the filter box (applied 300 ms later; quote a
text with spaces). `explorerState.table` is null or reports `name`, `page`,
`cursor` (key paging), `sort`, `desc`, `filter`, `total`, `hasMore`,
`loading`, `error`, `range`, `rows` (cell texts), `widths`, `column` (the
keyboard header cursor) and `contentX`;
`scrolls.grid` is the row grid. The Explorer holds keyboard focus, so a
`dotool` click on the filter box followed by `type` does reach it: Enter
applies and hands focus back (`h` then closes the table), Esc clears a
non-empty filter, then hands focus back to the table on an empty one. A
`dotool` click anywhere else while the filter is focused only releases it.
Preview keyboard focus: `test explorerKey l` on a text, PDF or SQLite row
focuses the preview (`explorerState.previewFocused`, plus `tableSelection`
for the card cursor); `explorerKey` then drives `j`/`k`/`g`/`G`/`h`/`l`/`s`/
`[`/`]`/`/` there, but passes no key code, so `Ctrl-d`/`Ctrl-u`, arrows and
Esc need real `dotool` keys (`key ctrl+d`, `key esc`; `escape` is not a
dotool key name). Never send Enter with real keys unless the preview is
focused on a table list: on a file row it opens the actions menu, and a
second Enter runs its first action (VS Code).
Archives: selecting an archive gives `previewKind:"dir"` with its top level,
and `test explorerEnter` / `explorerLeave` walk in and out of it (the path
continues past the archive file, e.g. `…/t.zip/b`). `test explorerNavigate`
straight to a path inside an archive only works after the archive was
selected or entered in this panel session (the index is dropped on close).
A failed archive reports `previewReason:"archive-error"` with
`previewError` "Encrypted archive" or "Cannot read archive"; an encrypted
member previews as `meta` with "Encrypted file". `explorerActionOpen` returns
false inside an archive and on an archive row. Fixtures: `bsdtar -a -cf x.zip
dir`, `7z a -p… -mhe=on` for header encryption, `7z a -tzip -p…` for an
encrypted zip, and a sparse `truncate -s 300M x.tar.gz` for the size limit.
Multi-key and modifier
motions have seams: `test explorerMotion <gg|G|halfDown|halfUp>` mirrors
`gg`, `G` and `Ctrl-d`/`Ctrl-u` (half a viewport, cursor kept visible), `test
explorerHome` mirrors `~`, `test explorerBack` mirrors `-` (one step back to
the directory visited immediately before the current one), and `test
explorerHidden <true|false>` sets the `.` toggle idempotently (hidden entries
are shown on every open; the toggle is never saved). None of them move the
real cursor or focus; real keys rely on the panel's exclusive keyboard focus.
`explorerState` adds `scrolls` with each pane's `contentY`/`maxScroll`/
`animating` (parent/current/preview plus the text preview) and `active`, the
driver that received the last wheel, so wheel routing is asserted without
screenshots; the wheel itself has no synthetic seam.

Search: `test explorerSearch <query>` opens the inline prompt if needed and
sets the query through the prompt's `TextInput` (the same path as typing;
idempotent, empty string clears the draft), `test explorerSearchCommit` /
`test explorerSearchCancel` mirror Enter / Esc (Enter keeps the jump and the
query, Esc restores the selection and scroll from before `/` and reactivates
the previously committed query), and `test explorerSearchStep <n|N>` cycles
the committed matches with wrap-around (false when no query is committed).
`test explorerState` adds `searchOpen`, `searchQuery` (draft while open,
committed afterwards), `searchMatches` (matching row indices) and `searchIndex`
(its position in `searchMatches`, -1 when none). Matches are highlighted, rows
are never hidden, and the jump/step is deterministic; real `/`, letters, Esc
and Enter work because the prompt takes keyboard focus.

Sort and Linemode: `test explorerSort <n|N|m|M|s|S|e|E>` sorts the current,
parent and preview listings by name/mtime/size/extension (uppercase reverses
that key's default direction; directories stay first), and
`test explorerLinemode <s|m|p|o|n>` sets the current column's right-aligned
field (size with a directory item count, mtime, permissions, owner:group,
none). Both are independent and reset to name / none on every open.
`test explorerKey <text>` feeds one Normal-mode key through the real handler,
so the `,`/`m` prefixes and the cancel-on-non-match rule are asserted without
injected input (a `,q` must not close the panel or sort). `explorerState` adds
`sort`, `sortReverse`, `sortLabel`, `linemode` and `pendingPrefix`;
`test explorerRow <index> <current|parent|preview>` (both arguments required)
returns that row's name/kind/linemode text plus size/mtime/mode/owner:group, so
ordering and field values are asserted without a screenshot. Directory counts are read only for
visible rows, one bounded `find -maxdepth 1` per directory. Entering,
revealing into or refreshing a directory counts them again; the old count stays
until the new one arrives.

Bookmarks: `test explorerBookmarkState` dumps the twelve slots
(`number`/`path`/`exists`) plus `loaded`; `exists` is refreshed on load, on
every change and on each open, so poll it after editing the filesystem.
`test explorerBookmark` mirrors `b` on the selected row (a directory
adds/removes it in the first free slot, a file flashes `Only directories can
be bookmarked`); `test explorerBookmarkJump <n>` mirrors F1–F12 (`false` for
an empty slot or while a previous check is still running; the jump verifies
the directory with one `test -d`, so poll `explorerState.path` afterwards; a
missing directory leaves the path unchanged and shows `Bookmark missing` in
the preview);
`test explorerBookmarkOverlay <true|false>` opens/closes the modal list
(idempotent); `test explorerBookmarkMove <±1>` mirrors `j`/`k`,
`test explorerBookmarkReorder <±1>` mirrors `J`/`K` (F-numbering follows the
new order) and `test explorerBookmarkDelete` mirrors `d`.
`explorerState` adds `bookmarkOpen`, `bookmarkSelection` and `flash` (the
transient hint text). Close the overlay with `B` (or Esc) before driving
Normal-mode keys; while it is open every key is consumed. State lives in
`~/.local/state/quickshell/explorer.json` (`{"slots":[...]}`), written on
change; delete the file to reseed F1 with `~/dev` on the next start.

Zoxide jump: `z` opens a modal overlay whose input lists the top four
`zoxide query` matches live (empty input lists the top directories; the
current directory is excluded). `test explorerZoxide <query>` opens it if
needed and sets the text through the input (false while another overlay or the
search prompt is open), `test explorerZoxideMove <±1>` mirrors ↑/↓,
`test explorerZoxideAccept` mirrors Enter (deferred until a running query
ends), `test explorerZoxidePick <index>` mirrors F<index+1> and
`test explorerZoxideClose` mirrors Esc. A pick also runs `zoxide add <path>`,
which raises that path in the user's real database: pick a throwaway directory
added with `zoxide add`, then `zoxide remove` it. `explorerState` adds
`zoxideOpen`, `zoxideQuery`, `zoxideResults`, `zoxideSelection`,
`zoxideStatus` (shown when there are no results) and `zoxideBusy`.

Path actions: Enter on any row (file or directory, except an archive or
anything inside one) opens a modal overlay
listing the seven actions with their letters and the selection on the first;
`j`/`k` move it, Enter runs the selected action, Esc closes only the overlay,
and a letter runs that action at once. While it is open every key is
consumed. Shift+Enter opens it for the current directory instead of the
selected row, and so does Enter in an empty directory.
`test explorerActionOpen` mirrors Enter, `test explorerActionOpenCurrent`
mirrors Shift+Enter,
`test explorerActionMove <±1>` mirrors `j`/`k`, `test explorerActionClose`
mirrors Esc, and `test explorerActionRun <letter>` runs the action through
the same path as the overlay (REAL: `c`, `t`, `o`, `v` and `s` launch
windows — announce first and close them afterwards — `y` overwrites the
clipboard). Every action closes the Explorer. `explorerState` adds
`actionOpen`, `actionSelection`, `actionPath`, `actionLetters`,
`actionLabels` and `actionCommands` (the argument array each action would run,
null for Send to phone). Hyprland starts each action (`Hypr.launch` quotes the
arguments), so it gets the session environment, not the shell's: `c` is
`code <path>`, `t` is `kitty -d <dir>`, `o` is `xdg-open <path>`, `y` is
`wl-copy <path>`, `v` is `kitty -d <dir> -e nvim <path>`, `s` is
`strata <dir>`; `dir` is the selected directory or a file's parent.
`p` (Send to phone) does not close anything: it swaps the overlay to a phone
chooser (`phoneMenu`) listing every paired KDE Connect phone in id order, F1
for the first; an unreachable one is muted and F-key/Enter on it does
nothing. F-keys, `j`/`k`, Enter and Esc work there; `explorerKey` passes no
key code, so `test explorerPhoneSend <index>` stands in for F<index+1>/Enter
(false on an offline phone). A send is REAL (`kdeconnect-cli --share`):
announce first, check the phone's `Download/` over the KDE Connect SFTP mount
and delete the file afterwards. A send closes only the overlay and flashes
"Sending to <name>". `explorerState` adds `phoneMenu` and `phones`
(name/reachable/route).

Drag and drop: a row drag is a native Qt `Drag.Automatic` and has no driver
seam, so verify it with input injection (`dotool`), announced 2 s ahead with
`quickshell ipc call notify send ... normal` per `AGENTS.md`. Press the row
(`mouseto` fraction of the 3840x1080 layout, `buttondown left`), move past the
10 px threshold, hold over the drop target and `buttonup left`; confirm with
the target application's own readback and a `grim` capture. `explorerState`
reports `dragActive`, true only while a drag is in flight, and `dragPath`, the
source the drag started from. The Explorer closes
on every drag end, drop or cancel (Qt Quick reports `IgnoreAction` for both),
so assert `explorerState.open:false` and `dragActive:false` afterwards rather
than expecting a success signal; a release back inside the card also closes.
A lost button release is recovered by the next key (`test explorerKey` clears
`dragActive` and closes) or by any close of the panel, which also clears it.

Cache, watch and preload (docs/adr/0021): `test explorerCacheState` dumps the
panel's `listings` (per cached directory: `count`, `stamp`, `watched`), the
`previews` records in LRU order, `previewHits`/`previewMisses`, the `probes`
item-count cache, the `watched` set handed to `inotifywait`, the pending
`readQueue`/`previewQueue` and the `preloadImages` URLs. The panel closes on
focus changes and cursor exit, so reopen it (`openPanel explorer eDP-1`) before
each step of a scripted run. Assert instant navigation by reading
`explorerState` right after `explorerMove`/`explorerEnter` with no sleep: a
cached target already reports its `previewKind` and a non-loading column.
Preloads settle ~150 ms after the cursor stops, so sleep ~1.5 s before reading
`previews`. Live updates need a real change on disk in a directory the panel
watches (`touch`, append, `mv`, `rm` in a temp directory), then ~2 s for the
250 ms settle plus re-read; `ps` should show one `inotifywait -m` per
`watched` path while open and none after close. Directories over 20,000 items are not watched; under the name sort their
preview shows only the first rows (`services/explorer-head.sh`, no full
read), under other sorts `previewReason: large-directory` instead
(`/nix/store/.links`). Entering a directory probed over 5,000 items under the
name sort shows those first rows (`count` = two viewports, `loading:true`)
before the full listing replaces them with the cursor kept on the same name. `explorerCacheState`
lists `heads` (paths with first rows kept). Mouse: a click in the parent
column jumps there, a click in the preview column enters it on that row, the
back/forward buttons are `h`/`l`; `dotool` has no side buttons, so press them
through a `python3-evdev` `UInput` (`BTN_SIDE`/`BTN_EXTRA`) after a 1 px motion.
`explorerState` reports `pointerRow` (the current-column row under the
pointer, -1 outside it); preloads cover it ±4. Each `dotool` run is a fresh
device that drops its first events: start the session with `sleep 0.6`, and
`mouseto` a different spot first when the pointer already sits on the target.
Row icons come from the vendored theme under `assets/material-icons/`
(regenerate with `tools/material-icons/vendor.py`); judge them with a `grim`
crop, `explorerState` does not report them.

## Dashboard

`test dashState` dumps players (identity/playing), the manual pick
(-1 = auto), and the shown target with its playing flag and ticking local
position; `test dashPick <index>` sets the manual pick (false when out of
bounds); reopening resets the pick. `test dashPlayerOpen` opens the MPRIS
player dropdown, `test dashMonth <±1>` steps the calendar month (returns the
new month; slides are not capturable — the calendar slides its day numbers
and week numbers vertically, the "wk" label and day names stay put). The
player dropdown selection and MPRIS transport/seek have no driver seam —
seeks change real state.

## Bar clock

`test clockAltTime <true|false>` sets the alt-time display directly — the
same flag the pill's right-click toggles (system zone with its own
abbreviation vs WITA: +1 hour, labelled `WITA`). Verify with `test shotBar`;
the flag is global across screens and resets on reload or restart.

## Notifications

`test notifState` dumps dnd/idle/locked, tracked notifications (urgency,
sticky, ticking remaining ms, hoverPause) and store state (unread, lastSeen,
loaded history count, exhausted); `test bannerState` dumps the banner
(present, app/summary/body/urgency/actions, hasImage, ticking banner
remaining ms, suppressed) — the eDP-1 clock/bell pill morph is driven by the
same arrival. Senders drive the live paths through an external D-Bus sender:
`env -u LD_LIBRARY_PATH notify-send -u critical …` (sticky, red border),
`-h string:sound-name:bell` (chime override), transient/resident via
`-h boolean:transient:true` / `-h boolean:resident:true`.
`quickshell ipc call shell setIdle <bool>` / `setLocked <bool>` drive the
countdown gate and the lock suppression — manual overrides of the shell-owned
idle detection (docs/adr/0010); nothing else writes `Notifs.locked`.
`test bannerShot` captures the morphed pill (poll `shotPoll`);
`test bannerDismiss` mirrors the banner right-click (dismiss early — real,
announces first), `bannerDismissAll` mirrors middle-click.
`test notifQuery <sql>` / `test notifRaw` run read-only sqlite against
`~/.local/state/quickshell/notifications.db` and poll the result — use for
retention, soft-delete and lastSeen assertions, never for writes (the mirror
would desync). `test notifScrollState [screen]` dumps the notification list's
scroll state (position, contentLength, heightMismatches, contentY,
contentHeight, viewportHeight, count, maxScroll, thumbY, thumbHeight,
dragIndex, topIndex, firstCardY, lastEnd) — read-only, the scroll-position
seam for thumb/wheel assertions. Assert on `position`/`contentLength`:
`contentY`/`contentHeight` are the ListView's own estimates. Card heights are
computed in `panels/NotificationCardMetrics.qml`; at rest `heightMismatches`
must be 0, anything else means the card layout changed without it.
`test notifScrollTo <position> <screen>` moves the list to a `position` in px
without the cursor, clamped to the list (0 is the top, 999999 the end; reaching
the end loads older history); false when the panel is closed. History row delete and
panel action buttons have no driver seam (clicks are real); the countdown
only advances while not idle, so idle pause is asserted via `remaining`
freezing in `notifState`/`bannerState`, not wall-clock.
`test notifStacks '{"entries":[{"app":"WhatsApp","summary":"Alice","body":"a1","ts":1700000000}]}'`
feeds synthetic entries (absolute numeric `ts` required; optional
`urgency`/`transient`/`active`/`sortId`) to `NotifStacks.stacksFor` and returns the
resulting stacks — thread key, count, day, newest `ts`, `sortId` and members with
their own day — so gap splits, chaining and midnight-crossing cards are asserted
without waiting an hour or writing the archive. Called with no fixture (or
`'{"screen":"eDP-1"}'`) it dumps the open panel's live stack model plus
`closingCount`/`frozen`. Quickshell IPC reads a bare `[...]` argument as an
argument list, so the array must sit inside the object.

## Lock

`test lockPreview <true|false>` opens/closes the eDP-1 preview (no arg
toggles); `test lockAttempt <password>` submits through the REAL PAM stack —
wrong passwords are safe and expected in tests, the correct password closes
the preview or unlocks for real; `test lockState` dumps
preview/locked/secure/attempts/error/capsLock/authenticating/passwordLength —
never the password itself; capture with `test shotPanel lock eDP-1`. Locking
engages IMMEDIATELY on the trigger (~90 ms after SUPER+L via
`~/.local/state/quickshell/lock-trigger`, FileView watch; the trigger
protocol in docs/adr/0008 guards against stale content). The real lock
(SUPER+L, power-menu rows) is user-tested manually.

Blackout (the power-menu row between Lock and Lock & Suspend) is also
user-tested manually: it really locks, switches every output off through
DPMS and swallows input until Alt+Enter. `test lockState` reports `dark` so a
state inspection can confirm it ended; waking goes through
`quickshell ipc call shell wakeScreen`, which also does a plain DPMS on when
not dark.

## Idle chain (docs/adr/0010)

`test idleState` dumps the loaded config
(loaded/configEnabled/idleSeconds/stages), detection (detected/manual/idle),
dim state (dimmed/preDim/brightness), chain state
(chainRunning/chainApplied/chainElapsed/chainArmed) and the media hold
(audioPlaying/mediaHold) — read-only, no cursor or focus effects.
`test idleArm <idleSec> <dimSec> <dpmsSec> <lockSec>`
(all four args required by the ipc; 0 keeps that loaded timeout) arms a
short-timeout IN-MEMORY config (idle.json is never written; pass 0 to keep a
loaded timeout, suspend has no override); `test idleDisarm` restores the
loaded config. Arm is NOT idempotent — a second arm while armed returns
`armed:false`, disarm first. Real effects when the elapsed time is reached:
Dim (every monitor to 0, ddcutil first, brightnessctl last), DPMS off
(global), Lock (the same engage as SUPER+L — the session is LOCKED for real,
reloads are refused and the password is needed) — announce first and snapshot
brightness (`dimmed`/`preDim`/`brightness` in `idleState`); any input reverts
applied stages (DPMS on, pre-dim brightness back). While Blackout is active,
input does not revert DPMS and the Suspend stage is skipped like Caffeine.
`test idleDimRoundTrip`
does a real dim to 0 with its own announce toast and auto-restores after 4 s
— read `dimmed`/`preDim` back through `idleState` while it runs. Suspend
never fires while armed (gated in the engine, not time-skipped), so a live
suspend test is user-run. Arming also bypasses the Media hold, so `idleArm`
still fires with media playing; verify the hold on the unarmed config
instead: play real audio with `test musicCmd play` and watch
`audioPlaying`/`mediaHold`/`chainRunning` — the hold arms after three
seconds of playback, and `chainRunning` drops to false with `chainElapsed`
reset. Reload caveats: after editing idle services prefer
`reloadNow true`; a soft reload while dimmed keeps `dimmed`/`preDim`. When
the session is idle, the next input restores; when it is active, the restore
comes about 6 s after the reload, even if input arrives sooner. A hard reload (`reloadNow true`) or restart while dimmed, or any
reload while the Dim is still being applied, loses them (`dimmed:false` with
hardware still at 0) — restore manually (`brightnessctl set <n>%`,
`ddcutil setvcp 10 <n>`).
