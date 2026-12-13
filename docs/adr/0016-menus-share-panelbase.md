# All menus are built on PanelBase

## Status

accepted

## Context

Ten menus share the same card shape, wheel scrolling and slide animation.
Per-panel reimplementations drift (shadow recipe, dismiss handling, slide
timing), and each drift is a separate bug.

## Decision

All ten menus are built on `panels/PanelBase.qml` (card + Flickable + wheel
scroll + slide). Its knobs: `attached` (concave vs floating rounded, and
hides the bar when a floating one opens), `vertical`/`topMargin`,
`cardWidth`/`maxCardHeight`, `concave` (an attached card without the concave
top flares: square top corners flush with the bar; the Explorer turns it off on
HDMI-A-1, where it is exactly the bar's width and the bar squares its bottom
corners while the Explorer is open or closing there, rounding them as it
slides up once the card is gone), `externalRequested`, `exclusiveFocus`,
`dismissOnBackdrop`, `autoFocusKeyCatcher`, `cancelItem` (panel-wide
edit-cancel overlay with an input hole; `VolumePanel` feeds it
`activeNameEditor`, `testDispatch(x, y)` emulates a press for tests),
`captureEscape` (Esc reaches `keyPressed` first and closes the panel only when
left unaccepted, as while `popupOpen`, without the popup's mask and keep-open
side effects; the Explorer sets it while a preview holds the keys).

Floating menus (`attached: false`) use a plain rounded `Rectangle` instead of
`components/BarSurface.qml` (the concave shape belongs to the bar and
attached cards).

Scroll the menu with `MouseArea.onWheel`, not a `WheelHandler` child — a
`MouseArea` consumes the wheel, so the handler never fires.

## Consequences

Behavior fixes land once in PanelBase. New menus start from it rather than
re-deriving the card/wheel/slide stack. `cancelItem`/`testDispatch` are part
of the component's contract, not panel internals.
