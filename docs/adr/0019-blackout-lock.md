# Blackout: a dark lock that ignores input

## Status

accepted

## Context

The power menu had Lock and Lock & Suspend but nothing for "leave the
machine locked, screens physically off, and awake". Lock & Suspend gets the
dark screen by suspending; the existing blackout cover (docs/adr/0008) only
fades to black while suspending, and any click dismissed it. The password
field underneath stayed focused and enabled, so typing blindly could unlock
the session with the screens still dark.

The required shape is stricter: real DPMS off, no idle suspend even with
Caffeine off, every key and click swallowed, and Alt+Enter as the only input
that lights the screens and returns to the normal Lock screen. Typing the
correct password while dark must do nothing. Lid close must still suspend,
so this cannot be a system-wide sleep inhibitor.

Hyprland's `misc:mouse_move_enables_dpms` and
`misc:key_press_enables_dpms` are both off on this host, so DPMS off stays
dark under pointer and keyboard input. Alt+Enter is a global Hyprland bind,
which consumes the key before the lock surface sees it; its locked branch
already ran `dpms enable`, so the shell needs an IPC hook to leave its own
dark state on the same press.

## Decision

The power menu gains a Blackout row between Lock and Lock & Suspend, held to
confirm like the other non-Lock rows. It runs `LockState.lockDark()`: fade
the black cover, engage the real lock after the fade, then switch every
output off through `hl.dsp.dpms({ action = "off" })`.

While `LockState.stayDark` is set, the lock surface accepts no input: the
password field is disabled and unfocused, a full-surface catcher swallows
keys, the black cover ignores presses, and `LockState.submit()` refuses.
The Idle chain treats `stayDark` like Caffeine for the Suspend stage and
never reverts DPMS on input, so the screens stay off for as long as the mode
lasts. Lid close and manual suspend are untouched because no logind
inhibitor is taken.

Alt+Enter wakes through the existing bind: it still runs `dpms enable` as a
fail-safe, then calls `quickshell ipc call shell wakeScreen`, which lights
the outputs and clears `stayDark`, fading the cover out over the normal
Lock screen. The mode ends at that reveal; normal locked idle resumes. A
wake from lid-close suspend re-asserts DPMS off while dark, so a resumed
machine stays black until Alt+Enter. Shell startup forces DPMS on, so a
crash while dark cannot leave the outputs off with no shell to wake them.

## Consequences

Blackout is not a sleep inhibitor: the shell's own 1.5 h idle suspend is
skipped, but closing the lid still suspends, and a manual `systemctl suspend`
works. On resume the session is still locked and still dark. The DPMS
stability depends on the two `misc` DPMS-wake options staying off; enabling
either would make pointer or keyboard input light the panels while the
cover keeps them black. If the shell dies while dark, the compositor keeps
the outputs off and input cannot wake them until Alt+Enter's `dpms enable`
(the shell IPC is then a no-op) or the next shell startup.

## Addendum: Lock & Blackout and the No-lock hold

The row is labelled "Lock & Blackout", matching "Lock & Suspend". While the
No-lock hold (glossary) is on, both rows strike through `Lock &` and run
without locking: Blackout passes `engageLock = false` to
`LockState.lockDark()`, so the cover, DPMS off and input swallowing still
apply but `ensureDark()` never engages the lock, including after a wake from
lid-close suspend. The hold is read when the row fires; toggling it during
the fade changes nothing.

Without the real lock, the cover alone left every Hyprland shortcut live
behind it, and the global Alt+Enter bind would have opened the power menu
instead of waking. So while `stayDark` is set, locked or not, `LockState`
switches Hyprland into a `qs-blackout` submap defined at runtime through
`hyprctl eval`. Its only bind is Alt+Enter: DPMS on, submap reset, then
`shell wakeScreen`, which fades back to the desktop or the Lock screen.
Resetting the submap inside the bind keeps the old fail-safe — if the shell
died while dark, Alt+Enter still lights the screens and restores every
shortcut. The submap's bind handle lives in a Lua global and is unbound
before each redefinition, so re-entering never stacks binds; shell startup
resets the submap. Defining it in the Hyprland config instead was rejected
to keep the Blackout's whole behaviour in this repo.
