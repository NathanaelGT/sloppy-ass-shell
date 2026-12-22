# Testing in the sandbox

`tools/sandbox/sandbox` runs this config in an invisible second desktop: real
Quickshell and Hyprland (with the user's own Hyprland config, minus autostart
and monitor setup), two virtual 1920x1080 monitors named `eDP-1` and
`HDMI-A-1`, and simulated devices. It cannot reach the user's session, network
or hardware, apart from the AMD GPU it draws with. Its home folder
holds sample files plus copies of the config folders listed in `home_paths`;
writes are thrown away. Other drives are not visible. Nothing done
inside it needs permission or a notification to the user, including the power
menu.

## Commands

```
tools/sandbox/sandbox start [-n NAME] [--ref REF | --tree DIR] [--show DIR] [--minutes N]
tools/sandbox/sandbox run [-n NAME] 'COMMANDS' | FILE
tools/sandbox/sandbox restart [-n NAME]
tools/sandbox/sandbox log [-n NAME]
tools/sandbox/sandbox stop [-n NAME | --all]
tools/sandbox/sandbox list
tools/sandbox/sandbox smoke [--ref REF | --tree DIR]
tools/sandbox/sandbox compare REF 'COMMANDS' | FILE
```

1. Start one, keep it for the whole task, and stop it at the end. It is ready
   in about 3 s, each `run` adds about 0.2 s, and it stops itself after 120
   minutes. One sandbox uses about 420 MB, so run at most three at once
   (`smoke` and `compare` use two each) and stop only the ones you started.
   With four or more, starts and clicks have failed at random; rerun with
   fewer before trusting such a failure.
2. It uses the working tree. After an edit, `restart` loads it (about 1 s).
   Simulated devices keep their state; `stop` and `start` reset them.
3. `smoke` checks every panel on both screens, input, lock, popups, the power
   menu and shell errors in about 30 s. Run it before finishing any change. On
   failure it prints where it left the log and a screenshot of each failed
   check.
4. `compare` runs the same commands on `REF` and on the working tree, then
   compares the output, exit code and every screenshot. It prints where the
   results are; delete them afterwards. The clock can cause differences.
5. `start` refuses to run when its isolation check fails. Fix the cause; never
   skip `check.py`.
6. `--show DIR` makes one real folder visible, read-only, for example to test
   the Explorer on a large directory.

## Helpers inside `run`

`run` takes bash and returns when everything it started has closed its output,
so end background commands with `>/dev/null 2>&1 &`. Interrupting `run` does
not stop the commands inside; after a timeout, `stop` and `start` again. Screenshots land in
`/tmp/agent/quickshell/sandbox/<name>/box/out/`, which `stop` deletes.

| Helper | Use |
|---|---|
| `q FN ARGS` | test driver call, already armed (`docs/agents/testing.md`) |
| `shell FN ARGS` | `quickshell ipc call shell` |
| `open_panel NAME [SCREEN]`, `close_panel` | open or close a panel and wait for the animation |
| `shell power` | open the power menu on the focused monitor; `F2` to `F5` (blackout, suspend, reboot, shutdown) need a hold of 750 ms |
| `focus_screen SCREEN` | focus a monitor; closes an open panel |
| `shot NAME [SCREEN]` | save `NAME.png` |
| `mouse STEP...` | `move:X,Y` (3840x1080 layout), `click[:right]`, `down`, `up`, `scroll:N` (positive is down), `wait:MS`; a held button is released when the command ends |
| `keys TEXT`, `keys -k Escape`, `keys -P F5 -s 1200 -p F5` | type, press, hold |
| `device ...` | change a simulated device; without arguments it prints the list |
| `monitor unplug`, `monitor plug` | remove or add `HDMI-A-1` |
| `actions` | what `systemctl` and `hyprshutdown` were asked to do |
| `until_true CMD` | wait up to 5 s for a command to succeed |
| `shell_errors` | print QML errors that are not in `known-errors`; no output means none |

```
tools/sandbox/sandbox start
tools/sandbox/sandbox run 'open_panel network; device wifi drop; sleep 1; q wifiState; shot wifi'
tools/sandbox/sandbox stop
```

## What is simulated

1. Wi-Fi: `HomeNet` (connected), `Cafe Guest` (open), `Neighbour`. Any
   password is accepted. `nmcli` works.
2. Bluetooth: `Test Headphones` (connected), `Test Keyboard`.
3. Battery at 62 %, a phone named `Mock Phone`, logind.
4. PipeWire and MPD are real, with two silent outputs, one microphone and three
   generated tracks.
5. The lock screen password is `test`.
6. `systemctl` and `hyprshutdown` only write to a log.
7. Caffeine is on, so the idle chain stays quiet. Turn it off with
   `shell setCaffeine false` to test it.
8. Notification history starts empty.

## What needs the real desktop

1. Real Wi-Fi or Bluetooth hardware, headphone modes, mouse settings.
2. NVIDIA, monitor brightness, suspend, flicker and tearing.
3. Real transfers with the phone, and anything that needs the internet.
4. Memory growth over hours or days.

The rules for that are in `AGENTS.md`.
