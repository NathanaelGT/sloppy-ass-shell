# The shared panel host is mapped only where a panel can open next

## Status

accepted

## Context

Every screen has one fullscreen transparent `panels/PanelHost.qml` window that
all menus render into, so opening a menu does not pay for mapping a window.
Keeping it mapped on every screen forever holds a fullscreen swapchain, a GL
context and a render thread per screen. After a menu closes, the layer textures
it used also stay allocated: Qt and Mesa hand freed textures back only when
that window renders again, and an empty host never does.

## Decision

- The host is mapped while its screen is focused (keyboard and IPC opens go to
  the focused screen), while its bar is hovered, and while it holds a loaded
  panel. It lingers for 5 s after the last of these ends.
- A fullscreen window on the screen still unmaps it unless a panel is shown or
  `Panels.open()` is moving one there.
- `Panels.open()` wakes the target host before it changes any panel state. A
  loaded panel that is reparented from a mapped host to an unmapped one crashes
  Qt ("Cannot use same item on different windows at the same time").
- After the last panel unloads, the host requests four redraws 700 ms apart so
  the freed textures are returned.

## Considered options

- Unmap the host whenever no panel is loaded: rejected, a cold keyboard open
  took about 80 ms longer to show its first frame.
- Keep every host mapped and only add the redraws: rejected, the unfocused
  screen still holds a swapchain and a GL context it cannot use.
