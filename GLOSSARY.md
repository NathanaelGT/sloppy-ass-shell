# Quickshell Bar Config

A hand-written Quickshell desktop shell: status bar, attached menus (panels), and
background services. This glossary covers the domain language of the shell's own
concepts, not general QML/programming vocabulary.

## Bar

**Pill**:
One of the bar's three right-side cluster widgets: the bell, the clock, and
the music widget. Pills rest side by side and can temporarily merge.
_Avoid_: widget (for bell/clock/music specifically), button

**Merge**:
Two Pills briefly sharing one blob: the clock is covered or joined by the
Banner on a notification arrival, or by the music widget's revealed title on
a playback event. Every merge happens on exactly one screen; the others stay
at rest.
_Avoid_: combine, morph

**Arrival**:
An event that can trigger a Merge: a notification arriving, or music
playback starting or advancing. Screen-scoped: a user-clicked arrival targets
the screen the click happened on; automatic and external ones target eDP-1.
_Avoid_: trigger, event (unqualified)

**Workspaces**:
The bar widget showing one group per workspace on the widget's screen: the
workspace number and every window icon, hairline-separated inside one
capsule. Clicking a group focuses the workspace, an icon focuses its window,
wheeling over a group cycles its windows, right-click opens the window
switcher. A sliding underline marks the focused window.
_Avoid_: taskbar, workspace bar

**Alt time**:
The bar clock's right-click display mode: WITA — one hour ahead, labelled
`WITA` — instead of the system zone with its own abbreviation. Display-only:
it changes what the clock shows, never the system timezone.

**Auto-hide bar**:
The bar's hidden-until-hover visibility mode: hidden until the cursor nears
the top edge of its screen. HDMI-A-1 runs this mode; contrast the pinned bar.
_Avoid_: hidden bar, collapsed bar

**Pinned bar**:
The bar's always-visible visibility mode with its screen space reserved.
eDP-1 runs this mode; contrast the auto-hide bar.
_Avoid_: fixed bar, static bar

**Tileless workspace**:
A screen's active workspace holding zero tiled windows — completely empty or
floating-only. While a screen's workspace is tileless, its bar stays visible
even in auto-hide mode; re-hides (deferred while the cursor is on the trigger
area) once any tiled window is on it.

**Attached menu**:
A menu rendered fused to the bar's underside, sharing the bar's concave top
corners. Most panels are attached.
_Avoid_: docked menu, bar menu

**Floating menu**:
A menu rendered detached from the bar as a plain rounded card, e.g. the
window switcher. Contrast the attached menu.
_Avoid_: detached menu

**Top-docked**:
The attached menu's fullscreen override: when a fullscreen window covers the
menu's screen, the menu docks flush to the screen's top edge on the overlay
layer instead of under the bar, keeping the concave shape. Under fullscreen
the compositor alpha-hides top-layer surfaces (the bar), so the bar gap would
be blank and attached menus on the top layer would be invisible.
_Avoid_: fullscreen mode, top mode

## Music

**Music panel**:
The menu attached to the bar's music widget, with two tabs.
_Avoid_: music menu (when precision matters)

**Folders tab**:
The music panel's library tab: a single drill-down browser over the library's
folders and collections.
_Avoid_: folder view, browse tab

**Queue tab**:
The music panel's tab showing the current play queue.

**Drill-down**:
The Folders tab's navigation model: one list at a time; opening a folder shows
its contents in place; moving up uses the breadcrumb. Replaces the retired pair
of an in-place expandable tree plus a separate browse list.
_Avoid_: tree view, browse view (both retired)

**Collection**:
A curated track list that is not a folder — Pinned and Favorites. Shown at the
root of the Folders tab alongside top-level folders.

**Source**:
The folder or collection the current queue was built from.

**Track**:
One song file in the MPD library.

**Search**:
The Folders tab's filter: matches tracks (title, artist, album, filename) in the
current folder's whole subtree, not the whole library. Inside a collection it
degrades to in-place title/artist matching. The Queue tab's in-place row filter
is a different thing and has no name of its own.
_Avoid_: library search, global search

**Pinned**:
A collection of tracks marked for heavy rotation and quick access.

**Favorites**:
A collection of tracks marked as loved.

## Dashboard

**Dashboard**:
The menu attached to the bar's clock widget: the now-playing card and the
month calendar. Shows nothing another panel already owns.
_Avoid_: control center (retired name)

**Now-playing card**:
The dashboard's mini-player for MPRIS players: one card for the active player,
navigable between players. Distinct from the Music panel, which drives MPD
only.

## Power

**Power menu**:
The menu of actions that end or pause the session: lock, lock & blackout,
lock & suspend, reboot, shutdown. While the No-lock hold is on, the
`Lock &` of blackout and suspend is struck through and skipped.
_Avoid_: session menu, session shell

**Power panel**:
The menu attached to the bar's battery widget: power draw, CPU, GPU and
memory stats, processes, and the Caffeine and No-lock hold toggles in its
header. Not the Power menu.
_Avoid_: battery menu, battery panel

**Hold-to-confirm**:
The destructive-action gesture: press and hold an action until it fires;
releasing early cancels. Lock is exempt and fires on press.

## Lock

**Locked**:
The shell's session lock: the shell itself holds the lock on every screen,
entered with SUPER+L or the power menu's Lock, exited only by the correct
password at the Lock screen. While locked, no Banner is shown; arrivals go
straight to History. _Avoid_: hyprlock — kept installed only as a manual
fallback, never the shell's lock

**Lock screen**:
The full-screen surface the shell shows while Locked: the live desktop
rendered blurred and dimmed behind it (compositor blur, docs/adr/0008),
with the clock and the password field. Typing is accepted only once the
compositor confirms the lock is secure. _Avoid_: login screen, greeter

**Blackout**:
The power menu's dark lock: the session locks (unless the No-lock hold is
on), every output is switched off through DPMS, and the dark cover swallows
every key, click and shortcut — typing a password cannot unlock or light
the screen. Alt+Enter is the only accepted input: it lights the outputs and
returns to the normal Lock screen — or the desktop, if the blackout did not
lock — ending the blackout. The Idle chain skips Suspend while blacked out,
caffeine or not; lid close still suspends through logind.
_Avoid_: dark mode, screen off

## Auth

**Polkit prompt**:
The under-bar credential card the shell shows when polkit requests
authentication (`pkexec`, GUI apps): pinned to the screen focused when
the request arrived for the whole flow, ignoring focus changes
(docs/adr/0011). _Avoid_: sudo dialog, password popup

## Notifications

**Banner**:
The bar's transient notification display: the clock and bell pills merge
into one blob that keeps their combined resting width and shows a
Notification group, then separate again when the display ends. The bell
anchors the blob's left edge and wears the Selected notification's app
icon while merged; the clock hides, freeing its slot for the notification.
It renders in its own overlay-layer window (`bar/BannerWindow.qml`) so it
always draws above open panel windows; the bell pill stays in the bar
window beneath it. eDP-1 only.
_Avoid_: toast (retired top-right stack), notification OSD — OSD is the
volume/brightness surface

**Notification group**:
The active notifications currently eligible for the Banner, newest
first; DND and Locked filter the group. It is the live moment, not the
Unread count or the History archive. _Avoid_: unread list, notification
stack

**Active notification**:
A notification still tracked by the shell, neither dismissed nor
expired. _Avoid_: unread (an archive concept)

**Compact state**:
The Banner's bar-height state: the clock, the latest notification's app
identity or the group count, and the latest summary. Sessions open directly
in Expanded (the blob merges and expands in one motion), so Compact is
retained in the state machine but not entered on arrival. _Avoid_: mini
banner, peek

**Expanded state**:
The Banner's state below the bar: the Selected notification in full,
plus the rest of the Notification group as compact rows. _Avoid_: detail
view, banner card

**Selected notification**:
The member of the Notification group shown in full in the Expanded
state; newest by default, promoted by clicking its row. _Avoid_: focused
notification

**OSD**:
The bottom-center surface announcing transient state: volume, brightness,
microphone. Flush to the screen's bottom edge with concave feet, it slides
up from the edge and back down, pinned to the screen it opened on. Never
shows notifications. _Avoid_: calling toasts OSDs

**DND**:
Do Not Disturb: the global notification mute. While on, arriving
notifications skip the Banner but are still archived to History;
Critical notifications ignore it. It resets when the shell restarts.

**Urgency**:
A notification's priority as declared by the sending app: Low, Normal, or
Critical. Critical bypasses DND and never auto-expires.

**History**:
The persisted archive of past notifications; dismiss or expire moves a
notification here. Entries are kept for 90 days; deleting an entry from
the panel only hides it until the age prune. Survives restarts.

**Unread**:
History entries that arrived after the panel was last opened. Drives the
bar badge count and clears when the panel opens.

**Thread stack**:
One thread's notifications — live and History alike — drawn as a single
entry in the notifications panel: app icon, app name and summary once, then
one block per notification with its own body and time, hairline-separated.
Threads are keyed by app name and summary, so each person or group within
one app stacks separately, and one card's `×` dismisses the whole stack.
_Avoid_: app stack, notification group, conversation card

**Thread stack gap**:
The sixty-minute silence that ends a Thread stack: a notification joins its
thread's stack while its gap to the previous member is under an hour, so a
steady thread forms one long card and a quiet one forms several. It is a
silence threshold, not a span limit — a chatty stack may cover hours or
cross midnight. _Avoid_: window, thread window

**Idle**:
Five seconds without keyboard or pointer input, detected by the shell.
While idle, a banner's countdown is paused; the first input resumes it. The
same input absence the Idle chain measures; the chain's stages simply sit at
longer timeouts.

**Idle chain**:
The staged response to absent input: Dim, then DPMS off, then Lock, then
Suspend, each at its own timeout since the last input, with the Media hold
(glossary) stopping the whole chain while media plays. Any input reverts
every applied stage in place — monitors wake and brightness returns to its
pre-Dim value — and waking from Suspend does the same immediately.

**Dim**:
The Idle chain's brightness stage: every monitor's brightness set to zero,
external monitors first (DDC is the slow setter), internal last, so both
appear to dim together. Reverting restores the pre-Dim value of each
monitor.

**Media hold**:
The Idle chain's pause while media plays: any MPRIS player reporting
playing, or MPD playing through its PipeWire stream, arms the hold after
three seconds of continuous playback, which stops the chain and resets it.
Every timeout therefore counts from the last input with no media playing,
or from the moment playback stops; a sub-second alert never arms it.

**Caffeine hold**:
The user-toggled block on the Idle chain's Suspend stage, toggled from the
Power panel header. Dim, DPMS off and Lock still run; only Suspend is
skipped, locked or not. Survives reloads, not restarts.
_Avoid_: caffeine mode, keep-awake

**No-lock hold**:
The user-toggled block on every automatic or bundled lock, toggled from the
Power panel header: the Idle chain's Lock stage is skipped, and Suspend
(idle or the power menu's) and Blackout run without locking. A lock already
held stays held; SUPER+L and the power menu's Lock still lock. Independent
of the Caffeine hold. Survives reloads, not restarts.
_Avoid_: disable lock, lock off, lock hold

**Chime**:
The arrival sound. Plays on every arrival not muted by DND (Critical
excepted) or Locked — even when the Banner is suppressed by an open
panel. An update that raises a notification to Critical also plays it,
unless Locked. Honors a sender-requested sound, else falls back by urgency.

## Wi-Fi

**Scan**:
The Wi-Fi panel's read-a-code flow: hold a Wi-Fi QR code in front of the
camera, or paste a screenshot of one, and the panel joins that network.
Contrast Share, which shows a code instead of reading one. _Avoid_: QR mode,
camera mode

**Share**:
The Wi-Fi panel's show-a-code flow: the qrcode action on a connected or saved
row renders that network's own code for someone else to scan. Contrast Scan,
which reads a code instead of showing one. _Avoid_: broadcast, QR panel
(unqualified — both flows are QR)

## Launcher

**Icon index**:
The set of icon names ThemeIcons knows are installed: every svg/png/xpm
file under the active theme's and hicolor's directories across the icon
data dirs. Persisted as `icon-index.json` in the shell state directory and
loaded when the singleton instantiates, so launcher app icons render
without waiting for the startup scan; the scan (fd over the theme
directories) rewrites the cache only when the discovered name set changed.
_Avoid_: icon cache (that name belongs to AppIconCache's per-app audio
overrides), icon theme

## Explorer

**Explorer**:
The shell's keyboard-driven, read-only path picker: browse the filesystem in
Miller columns with vim-style keys, choose a file or directory, and hand it
to a Path action. It never creates, renames, moves or deletes anything.
_Avoid_: file manager (that is Strata), file browser

**Path action**:
One thing the Explorer can do with the chosen path: open in VS Code, open a
terminal there, open with the default app, copy the path, edit in nvim, or
open in Strata.
_Avoid_: command, handler, open-with

**Bookmark**:
One of the Explorer's twelve numbered quick-jump directories, reached with
F1–F12. Only directories can be Bookmarks. Survives restarts.
_Avoid_: pin, pinned path (Pinned is the music collection), favorite

**Zoxide jump**:
Going straight to a directory by typing part of its path in the Explorer,
reached with `z`. Shares its ranking with the shell's `z`; browsing never
changes that ranking, only a jump does.
_Avoid_: search (that is `/`, within one column), fuzzy find

**Linemode**:
The single extra per-row field the Explorer's current column shows: size,
modified time, permissions, owner, or none. Independent of the sort order.
_Avoid_: detail column, info

**Large directory**:
A directory with more than 20,000 entries. The Explorer does not read it for
the preview column; it shows a notice until the user enters it.
_Avoid_: huge folder

**Preload**:
Reading the preview of the rows just above and below the Explorer cursor ahead
of time, so moving the cursor shows them without a wait.
_Avoid_: prefetch

## Devices

**Devices panel**:
The menu listing every Device currently connected: name, type, icon, battery
when the Device reports one, and whatever its Driver adds. It shows and acts
on Devices; connecting, pairing and forgetting stay in the Bluetooth panel.
_Avoid_: peripherals panel, gadgets panel

**Device**:
One wireless thing of the user's that is connected right now — over a USB
dongle, Bluetooth, or KDE Connect — and therefore listed in the Devices panel.
A phone counts only while KDE Connect can reach it. Narrower than the generic
word: a Bluetooth panel row, an audio output, or a UPower entry is not a
Device unless it is one of these.
_Avoid_: peripheral (a phone is not one), gadget

**Driver**:
The per-model support that gives a Device extra info or actions beyond the
common name, type, icon and battery — e.g. the REDMI headphones' ambient
sound mode. A Device with no Driver shows only the common fields.
_Avoid_: plugin, integration, handler
