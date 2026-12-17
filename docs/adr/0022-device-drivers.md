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
- `status(device)` is an error line (red); an optional `detail(device)`
  shows neutral info in its place when there is no error. The KDE Connect
  phone driver uses it for the route: `LAN`, or `Tailscale direct`/`relay`
  from `tailscale status --json` when the reachable address is in
  100.64.0.0/10 (KDE Connect switches between the two on its own).
- Phones are scanned paired, not just reachable: `ConnectedDevices.devices`
  keeps only reachable ones, `ConnectedDevices.phones` lists all of them in
  KDE Connect id order so the Explorer's Send-to-phone F-keys never shift.
  Files received from a phone are announced by `services/PhoneShares.qml`
  (a `dbus-monitor` on `shareReceived`, one detached `notify-send -A`
  script per file), so the shell also depends on `dbus-monitor`, `stdbuf`,
  `jq` and `tailscale`.
- A Driver may supply `drop(device, urls, imageName, imageData, linkTarget)`
  to accept a drag from
  another app (prototype: `.scratch/devices/issues/01-external-drop-prototype.md`).
  The bar Devices button opens the panel when such a drag enters it
  (`Panels.deviceDrag` carries the outline across), and one `DropArea` over
  the panel finds the card under the drag. Zen sends a `file://` URL for a
  file, the URL for a link, and `image/*` formats for an image, whose URL
  list holds the surrounding link when the image sits in one (X posts), so
  the image URL is read from Mozilla's `-promise-url` instead. A `blob:` or
  `data:` image URL (WhatsApp Web) only lives inside the browser, so its
  `image/png` drag bytes are written to the runtime-dir temp folder and sent
  as `<name>.png` (Zen's `image/jpeg` bytes are a lossy re-encode);
  the phone driver sends files, shares links, and downloads images (named
  from Mozilla's `-promise-dest-filename`) to a runtime-dir temp copy before
  sending, so the image is kept only on the phone. All sends, the Explorer's
  included, go through `services/phone-send.sh`. An auto-hidden bar
  (HDMI-A-1) reveals while any drag is over its top strip, since its hover
  reveal gets no pointer events during a drag. A Driver may also list
  `linkTargets` ({key, label, glyph}); a link-only drag splits its card into
  one drop zone per target. The phone offers Open (the phone's browser) and
  WhatsApp, which shares `whatsapp://send?text=<links>`: KDE Connect Android
  opens any shared URL with `ACTION_VIEW`, so WhatsApp's chat picker opens
  with the link typed in and the phone builds the preview WhatsApp Web often
  fails to load.
- Phone files are browsable everywhere through KDE Connect's SFTP mount,
  which lives at a random-id path under `/run/user`. The phone driver runs
  `services/phone-mount.sh` for every reachable phone on each scan: it mounts
  when the storage does not list within 5 s (unmounting a stale "Transport
  endpoint is not connected" mount first) and keeps `~/Phones/<name>/Internal`
  plus one link per other storage (its KDE Connect label) pointing into the
  mount, so the Explorer, Strata and terminals share one stable path. Links
  of an unreachable phone stay and dangle until it returns. A phone whose
  mount failed is not retried until it reconnects, since KDE Connect posts a
  "Failed to mount" notification per attempt. The card's Files
  chip mounts immediately and reveals `Internal` in the Explorer. Staying
  mounted keeps the phone's SFTP server running, a small battery cost
  accepted for zero-step browsing.
- `services/HeadphonePark.qml` parks the REDMI headphones while the user is
  away: locking (or a screen-off while unlocked, e.g. no-lock mode) reads
  the live mode, remembers it unless it is already Off, and sets Off;
  unlocking (or the screen coming back, when screen-off was the trigger)
  sets it back. A lock during a screen-off park takes over, so the mode
  returns only on unlock. Lock & suspend does not park (suspend, reboot and
  shutdown leave the mode alone); screen state is `LockState.screenOff`,
  which `dpmsOff`/`dpmsOn` keep. Headphones gone at restore keep the mode
  until they next connect. The remembered mode lives in memory only, so a
  reload while parked leaves them Off.
- A persistent link was not adopted; revisit if the headphones turn out to
  push mode changes made with their own button.
