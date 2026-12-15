# Device Drivers: one registry line each, protocol in JS over a socat pipe

## Status

accepted

## Context

The Devices panel auto-discovers Devices from four sources (UPower
peripherals, BlueZ connected devices, KDE Connect reachable devices, and
wireless-dongle input devices grouped by USB path) and shows the common
fields: name, type, icon, battery. Some models can do more — the REDMI
Headphones Neo switch ambient sound mode over a vendor RFCOMM protocol — and
others (the Logitech keyboard, the Sades mouse) have nothing usable on Linux.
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

The REDMI driver ports the protocol (frame building `fe dc ba c4 … ef`,
reply framing, the TLV walk for opcode `09`) into JS. QML JS cannot open an
RFCOMM socket, so a `Process` runs `printf '%b' <frame> | socat … | od -An -v
-tx1 -w1` and the driver exchanges bytes as `\xNN` escapes out and hex text
back — Quickshell's text stdin/stdout would mangle raw bytes such as `fe`/`ef`.
The link is killed as soon as the reply frame parses. Each action (status
read on panel open, one per mode click) opens its own short-lived link, as
the script did.
The bash script is no longer used by the shell.

## Consequences

- Adding a model is one file plus one registry line.
- The shell depends on `socat` and `od` at runtime.
- A persistent link was not adopted; revisit if the headphones turn out to
  push mode changes made with their own button.
