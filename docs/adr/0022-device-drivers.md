# Device Drivers: one registry line each, protocol in JS over a socat pipe

## Status

accepted

## Context

The Devices panel auto-discovers Devices from four sources (UPower
peripherals, BlueZ connected devices, KDE Connect reachable devices, and
wireless-dongle input devices grouped by USB path) and shows the common
fields: name, type, icon, battery. Some models can do more — the REDMI
Headphones Neo switch ambient sound mode over a vendor RFCOMM protocol — and
others (the Logitech keyboard) have nothing usable on Linux.
Per-model support must not leak into the panel or the discovery code.

The REDMI protocol already worked as a bash script
(`~/dev/redmi-headphone-neo/redmi-headphones`). Alternatives for running it
from the shell:

1. **Call the script in place**: couples the shell to a dev checkout and
   keeps the protocol in bash, outside the config.
2. **Bun script using `bun:ffi` to open `AF_BLUETOOTH` sockets**: no socat,
   but native FFI and far more code for a few bytes per action.
3. **Protocol in the driver's JS, `socat` as a dumb byte pipe**: chosen.

## Decision

Drivers live in `drivers/`, one `pragma Singleton` per model, registered by
one line in `services/Drivers.qml`; a Driver matches a Device by name or ID
and contributes extra info and actions. The panel stays driver-agnostic; a
Device with no match shows only the common fields.

The REDMI driver ports the protocol (frame building `fe dc ba c4 … ef`, reply
framing, the TLV walk for opcode `09`) into JS. QML JS cannot open an RFCOMM
socket, so a `Process` execs `socat` itself, fed by `printf '%b' <frame>` and
drained by `stdbuf -o0 od -An -v -tx1 -w1` through process substitutions
(unbuffered, or the reply only arrives when socat's half-close timeout ends;
socat as the process, so killing it frees the link at once instead of holding
it until that timeout) and the driver exchanges bytes as `\xNN` escapes out
and hex text back — Quickshell's text stdin/stdout would mangle raw bytes such
as `fe`/`ef`. The link is killed as soon as the reply frame parses. Each
action (status read on bar-button hover and on panel open, skipped while the
last known mode is under 5 s old; one per mode click) opens its own
short-lived link, as the script did.
The bash script is no longer used by the shell.

An action may carry a `group` (consecutive actions sharing one render as a
labelled row) and an `editValue` (right-click edits it inline; the panel
calls the Driver's `edit(device, key, value)`).

The Sades Raiden Pro driver ports the vendor's Windows tool, decompiled since
no protocol is published: 8-byte feature reports `07 <cmd> <args>` on the
2.4G dongle's interface 1. A write is `f5` (without it the mouse ignores the
rest), the settings, then `fa`, which pushes the dongle's whole settings copy
to the mouse — the dongle resets that copy to its own defaults when replugged,
so every write resends all three settings, as the vendor tool does: `02 i i`
active DPI stage, `04` six stage codes
(`v < 100 ? (v + 1) * 100 : (v - 49) * 200`, 0..179), `01` polling interval
in ms (8/2/1). The tool's button,
lighting and macro commands are not sent. Status `89` replies
`07 89 <battery %> ?? <interval> <stage> ?? ??`, refreshed by the mouse a few
seconds late, so the panel trusts its own write for 6 s before the readback;
battery 0 means the dongle has lost the mouse (wired mode, asleep). Over
the cable (`248a:5b49`, same interface 1) the mouse replies with battery 0
and byte 3 `02` (`01` through the dongle), so the wired Device shows
Charging without a percentage, and the driver's `hides(device, devices)`
drops the then-useless dongle Device. A wired `fa` fails its ioctl and the
mouse re-enumerates about 6 s later with the change applied; the helper
exits 4 when only the last frame failed, which the driver accepts when
wired. The DPI
table has no readback, so the last written table is kept in
`~/.local/state/quickshell/sades-mouse.json`. Feature reports need an ioctl,
so `tools/hid-feature/hid-feature.mjs` (Bun, `bun:ffi`) resolves the hidraw
node from `HID_PHYS` and only moves bytes.

## Consequences

- Adding a model is one file plus one registry line.
- The shell depends on `socat`, `od` and `bun` at runtime, and the Sades
  dongle's hidraw nodes need a `uaccess` udev rule (NixOS config).
- A driver may supply `hides(device, devices)` to drop a redundant Device
  and `battery(device)`; `ConnectedDevices` uses it for a
  Device with no battery of its own and refreshes those drivers on its scan
  timer.
- A persistent link was not adopted; revisit if the headphones turn out to
  push mode changes made with their own button.
