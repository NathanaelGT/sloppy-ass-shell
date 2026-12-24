# Brightness OSD appears on the screen it controls

## Status

accepted; amends the pin rule of ADR-0013 for brightness.

## Context

ADR-0013 pins the OSD to `Hypr.focusedScreenName` when a show starts. That is
right for volume, microphone and other global controls, but brightness is
per-display: the laptop keys drive the internal backlight (`eDP-1`) and the
external brightness keys drive a DDC/CI monitor. With focus on another
screen, the OSD announced the change on the wrong display.

## Decision

- `Osd.show()` takes an optional fifth argument, the target screen. When it is
  provided and currently connected, it becomes `pinScreen` even if a
  different screen is still pinned; when it is no longer connected, the pin
  falls back to `Hypr.focusedScreenName`. Without a target, the ADR-0013 pin
  rules stay unchanged.
- `Brightness` records the screen its last change actually targets in
  `lastTouchedScreen`: `eDP-1` for the internal backlight, the connector of
  the first DDC/CI display for external changes. `showBrightness()` passes
  that screen to `Osd.show()`.
- Volume, microphone and the remaining OSD callers keep the focus-derived
  pin.

## Consequences

- A brightness change moves the OSD to the affected display even if an OSD was
  already up on another screen: the old popup slides out and the new one
  slides in.
- Internal brightness is recorded as `eDP-1` because the backlight service
  already assumes `eDP-1`; external brightness follows the same first DDC
  display target as its `setvcp` command.
- When the affected screen is gone, the OSD falls back to the focused screen
  rather than disappearing.
