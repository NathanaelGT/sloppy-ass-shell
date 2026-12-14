# The shell owns the idle chain

## Status

accepted

## Context

The session had no idle detection. The dormant `~/.config/hypr/hypridle.conf`
carried an older shape of the idea — brightnessctl dim at 150 s, DPMS off at
300 s — but hypridle is not launched in the active Lua config, and its
listener model has no notion of reversion: it cannot remember which stages
fired, restore per-monitor pre-dim brightness, or gate one stage on another.
Meanwhile the shell already owned every ingredient: the `setIdle` IPC waited
for a real source, `services/Brightness.qml` drives both the internal panel
(brightnessctl) and the external monitor (ddcutil VCP 10), the lock is
shell-owned (docs/adr/0007), and suspend goes through
`LockState.lockAndSuspend()`. Quickshell 0.3.2 ships an `IdleMonitor`
(wayland idle-notify) that can honour idle-inhibit clients.

## Decision

Idle power management lives in the shell as the Idle chain (glossary), one
singleton driven by per-stage `IdleMonitor`s, leaving the hypridle configs
dormant and untouched:

- 3 min: Dim — brightness 0 on every monitor, external (ddcutil) first,
  internal (brightnessctl) last, so the visibly-slow setter goes first and
  both monitors appear to dim together. Pre-dim values are stored per
  display.
- 5 min: DPMS off, globally via the Hyprland dispatcher.
- 5 min 30 s: Lock — the same trigger-file path as SUPER+L, so the lock
  screen and its blur behave identically to a manual lock.
- 1.5 h: Suspend via `lockAndSuspend()` (already locked).

The Media hold (glossary) stops the chain while media plays, except while
the session is locked — locking counts as leaving, so playback does not keep
the screens on. Any MPRIS
player reporting playing, or MPD playing through its PipeWire stream, arms
the hold after three seconds of continuous playback; the chain then reverts
every applied stage and resets, so each timeout counts from the last input
with no media playing, or from the moment playback stops. The dwell keeps a
sub-second alert played by a web app's media session from arming the hold.
Detection is MPRIS plus MPD's PipeWire stream — no MPRIS bridge is wanted
for MPD.

Any input reverts every applied stage: DPMS on and pre-dim brightness
restored. Waking from suspend reverts immediately — monitors on, brightness
back — and if no input follows, the chain re-runs from wake with the full
timeouts, from the locked baseline while the session is still locked.
Locking starts the chain from `IdleConfig.lockedStartSeconds` (290 s) instead
of the detection timeout — DPMS then follows ~10 s after a manual lock and
suspend ~85 min from it, so a manual lock counts as leaving right away.
`IdleMonitor.respectInhibitors` is on, so wayland idle-inhibit clients
(e.g. fullscreen video) pause the chain, including while locked. It must
stay static: Quickshell 0.3.2 recreates the protocol notification when the
property changes, and the recreated notifier stops delivering `resumed`, so
input would never revert applied stages until the next reload.

The 5 s Idle (glossary) that pauses the notification countdown is the
shortest stage of the same mechanism: the chain, not an external process,
now feeds `Notifs.idle`.

## Considered options

- Revive hypridle as the driver: rejected — its listener scripts cannot
  track applied stages for reversion, cannot share per-monitor brightness
  state with the shell's Brightness service, and offer no test seams; it
  would duplicate state the shell already owns.
- Suspend unconditionally at the deadline: rejected — an overnight playlist
  would be killed mid-listen.
- Never run the chain while media plays: accepted later as the Media hold —
  a video must not dim, lock or suspend mid-playback, so an endless stream
  now keeps the machine awake until it stops. The per-stage Audio gate it
  replaced shared the same MPRIS/MPD detector, never gated Dim, DPMS off or
  Lock in practice, and became unreachable behind the hold.
- Stay dark after wake until the first input: rejected by the user — wake
  should present the lock screen lit, not a black surface.
- Internal monitor only for Dim: rejected — the user works on the external
  monitor; a half-lit desk is not a dimmed session.

## Consequences

Dim and DPMS off are real hardware actions: test runs must be announced
(the `routeStream` convention) and snapshots of brightness state taken and
restored. The Suspend stage is compile-time gated off in test mode — its
only verification is state inspection; a mis-timed test must never suspend
the session. ddcutil's setvcp latency (~1 s per display) is why Dim orders
external before internal. While dimmed, the pre-dim values are authoritative:
a user cannot change brightness mid-Dim (input would have reverted the Dim),
so restore always writes the stored values.

Wake detection follows `systemd-sleep` in the journal (`journalctl -f -t
systemd-sleep`), matched on "System returned from sleep operation" — gdbus is
not present in the session PATH and `/usr/bin` does not exist there, so the
logind PrepareForSleep monitor could never start; on resume the revert runs
regardless of whether the firmware re-lit the panels. The chain re-arming
from wake means a machine woken unattended re-dims after 3 min, blanks after
5, and suspends again after another 1.5 h — an untouched machine does not
stay lit indefinitely.

## Addendum: Caffeine hold

The Caffeine hold (glossary) skips only the Suspend stage, unlike the Media
hold which stops the whole chain: the user wants the machine awake, not the
screens lit. It applies while locked too, since enabling it is deliberate.
It lives in `PersistentProperties` so it survives reloads but never a
restart — a forgotten toggle must not keep the machine awake forever.
Turning it off past the Suspend deadline with no input (e.g. via IPC)
suspends on the next tick.

## Addendum: No-lock hold

The No-lock hold (glossary) skips the Lock stage, and the Suspend stage then
runs plain `systemctl suspend` (`LockState.suspendOnly()`) instead of
`lockAndSuspend()`, so the machine also wakes unlocked — the user chose this
over keeping Suspend's lock. Dim and DPMS off still run, and after an
unlocked wake the chain re-runs from the unlocked baseline. A session
already locked stays locked through Suspend: the hold never removes a lock.
Like Caffeine it lives in `PersistentProperties`, so a forgotten toggle
dies with the next restart. Turning it off past the Lock deadline with no
input locks on the next tick.
