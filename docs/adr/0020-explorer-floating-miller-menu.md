# Explorer: a standalone bar-attached menu with Miller columns

## Status

accepted

## Context

The Explorer is a read-only path picker driven by vim-style Normal-mode keys
(`hjkl`, `gg`/`G`, `/`, `b`, `m`, `,`, F1–F12). The launcher already owns
global lookups, and the music panel's Folders tab already browses a tree as a
single drill-down list (docs/adr/0001).

## Decision

The Explorer is its own bar-attached menu on `panels/PanelBase.qml`
(`attached: true`, exclusive focus) — the same attachment as the Launcher:
centred under the bar, sharing the bar's concave top corners, sliding down
from behind the bar on open and back up on close. It is opened by SUPER+E
through IPC `shell explorer`, and laid out as Miller columns (parent | current
| preview, 1 : 3 : 4) in a card of 60 % × 60 % of the screen.

Attachment routes it through PanelBase's top-docked mode
(docs/adr/0008), so over a fullscreen window it docks flush to the screen edge
instead of hanging below a hidden bar.

The current column is virtualized by hand — a `Flickable` with a `Repeater`
over the visible row slice, so only visible rows are instantiated (not a
`ListView`; spec:14's "virtualized list" is met): a directory is read in one
`find -maxdepth 1 -printf` pass plus one bounded `stat -L` pass over just the
symlinks whose target is a directory (chunked at 1000 paths; measured 0.25–0.83 s
read plus ~1.1 s chunked build for 76k entries in `/nix/store`), sorted in full.

A row starts a native Qt Quick `Drag` (`Drag.Automatic`) whose `text/uri-list`
is the encoded file URL of that one path; this was verified on Qt 6.12 to
deliver a real drop into a foreign Wayland window, so the `ripdrag` fallback is
not used. On this host kitty and a GTK drop target accepted the final code's
drag, while Brave's renderer received no DnD events in a later session (cause
unproven) and Strata ignored drops. While a drag is active the Explorer stands
down PanelBase's input
mask to the card-only region (the full-screen mask is what would swallow the
drop), its cursor-exit close (`exitCloseActive`, `keepOpen`, `exitTimer`) and,
as cheap insurance, its active-window close; exclusive keyboard focus needs no
change. Qt Quick reports `IgnoreAction` from `onDragFinished` for both a
delivered drop and a cancelled drag, so the Explorer cannot tell them apart and
closes on every drag end; a cancelled drag therefore closes it too.

## Considered options

- A launcher mode: rejected — Normal-mode letter keys clash with the
  launcher's always-typing search field.
- A floating, vertically centred card: rejected — every other shell menu is
  attached to the bar, and a centred card reads as a modal dialog rather than
  a menu, breaking the concave-corner and slide-down language the Launcher set.
- ADR 0001's single drill-down list: rejected — the Explorer is for orienting
  in an arbitrary filesystem, where the parent and preview columns carry the
  context a music library does not need.
- Reading the first N entries and loading more on scroll: rejected — readdir
  order is unsorted, so a partial read cannot show the first N entries of any
  sort order, and the full read is already fast; row creation was the cost.
