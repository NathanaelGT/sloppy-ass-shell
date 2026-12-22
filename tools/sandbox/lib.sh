OUT=$SANDBOX/out
export MPD_HOST=$HOME/.local/share/mpd/socket

q() {
  quickshell ipc call test "$@"
}

shell() {
  quickshell ipc call shell "$@"
}

until_true() {
  local deadline=$((SECONDS + ${TIMEOUT:-5}))
  until "$@" >/dev/null 2>&1; do
    if ((SECONDS >= deadline)); then
      return 1
    fi
    sleep 0.05
  done
}

driver_ready() {
  [[ $(q setActive true 2>/dev/null) == true ]]
}

start_shell() {
  local line
  line=$(sed -n 's/^ *hl\.exec_cmd("\(env .*quickshell\)").*/\1/p' "$HOME/.config/hypr/hyprland/execs.lua" | head -n 1)
  hyprctl dispatch "hl.dsp.exec_cmd(\"${line:-quickshell} >>$SANDBOX/shell.log 2>&1\")" >/dev/null
  TIMEOUT=15 until_true driver_ready || return 1
  until_true shell setCaffeine true
}

restart_shell() {
  pkill -x .quickshell-wra
  while pgrep -x .quickshell-wra >/dev/null; do
    sleep 0.05
  done
  start_shell
}

panel_is_open() {
  [[ $(q panelState "$1" | jq -r '"\(.open) \(.screen)"') == "true $2" ]]
}

open_panel() {
  local screen=${2:-eDP-1}
  q openPanel "$1" "$screen" >/dev/null
  until_true panel_is_open "$1" "$screen" || return 1
  sleep 0.7
}

close_panel() {
  shell close
  sleep 0.6
}

focus_screen() {
  hyprctl dispatch "hl.dsp.focus({ monitor = \"$1\" })" >/dev/null
  sleep 0.2
}

shot() {
  grim -o "${2:-eDP-1}" "$OUT/$1.png"
}

mouse() {
  "$SANDBOX_DEPS/bin/python3" "/run/sandbox/mouse.py" "$@"
}

keys() {
  wtype -s 80 "$@"
}

device() {
  "$SANDBOX_DEPS/bin/python3" "/run/sandbox/mocks/device.py" "$@"
}

monitor() {
  case $1 in
    unplug) hyprctl output remove "${2:-HDMI-A-1}" >/dev/null ;;
    plug) hyprctl output create headless "${2:-HDMI-A-1}" >/dev/null ;;
  esac
  sleep 0.8
}

actions() {
  cat "$SANDBOX/actions.log" 2>/dev/null
}

shell_errors() {
  grep -E 'TypeError|ReferenceError|Binding loop|Unable to assign|Cannot assign|is not a type|is not installed|Failed to load' "$SANDBOX/shell.log" | grep -vEf "/run/sandbox/known-errors" || true
}

check() {
  local label=$1
  shift
  if ! "$@"; then
    echo "FAIL $label"
    shot "failed ${label//\//-}"
    failures=$((${failures:-0} + 1))
  fi
}

field_is() {
  [[ $(q "$1" ${4:-} | jq -r "$2") == "$3" ]]
}

run_checks() {
  local errors pid
  pid=$(pgrep -x .quickshell-wra)
  source "$1"
  errors=$(shell_errors)
  if [[ -n $errors ]]; then
    check "no shell errors" false
    echo "$errors" | sort | uniq -c | head -n 10
  fi
  check "shell did not restart" test "$pid" = "$(pgrep -x .quickshell-wra)"
  echo "$(basename "$1" .sh): ${failures:-0} failed"
  ((${failures:-0} == 0))
}
