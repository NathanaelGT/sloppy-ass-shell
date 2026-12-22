# The OSD window is mapped only while it is shown

## Status

accepted; supersedes the mapped-once window of ADR-0013. Its shape, slide and
pin rules stay.

## Context

ADR-0013 kept one OSD window mapped per screen for the shell's lifetime,
because Hyprland's layer animation would play on top of the QML slide and no
per-surface override was known. Hyprland's `no_anim` layer rule is that
override. Two idle mapped windows cost about 14 MB of heap, 20 MB of GPU
memory and 14 threads.

## Decision

- The window is mapped while the OSD is shown or its slide has not fully
  retreated.
- It uses the `quickshell-osd` namespace. The Hyprland config, outside this
  repo, must hold
  `hl.layer_rule({ match = { namespace = "^quickshell-osd$" }, no_anim = true })`.
- It is never mapped while the session is locked or blacked out. The lock window
  is an overlay layer surface too, so an OSD mapped after it would be drawn
  above it.

## Consequences

- The first frame appears about 10 ms later; the slide itself is unchanged.
- Without the layer rule the OSD still works, but the compositor's fade and
  slide play on top of its own.
- An OSD shown while the polkit prompt is open is drawn above the prompt, no
  longer beneath it.
- No overlay surface is left to cost a fullscreen window its direct scanout
  while the OSD is hidden.
