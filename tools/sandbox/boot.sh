#!/usr/bin/env bash
set -uo pipefail

tool=/run/sandbox
python=$SANDBOX_DEPS/bin/python3
runtime=$XDG_RUNTIME_DIR

fail() {
  echo "$*"
  touch "$SANDBOX/failed"
  exit 1
}

wait_for() {
  for _ in {1..200}; do
    "$@" >/dev/null 2>&1 && return
    sleep 0.05
  done
  fail "timed out: $*"
}

bus() {
  sed "s|@TYPE@|$1|; s|@PATH@|$2|" "$tool/bus.conf" >"/tmp/$1.conf"
  dbus-daemon --config-file="/tmp/$1.conf" --fork --nopidfile
}

mocks_ready() {
  (($(busctl --system list --no-legend | grep -cE '^org\.(bluez|freedesktop\.(NetworkManager|UPower|login1)) ') == 4))
}

compositor_ready() {
  HYPRLAND_INSTANCE_SIGNATURE=$(ls "$runtime/hypr")
  export HYPRLAND_INSTANCE_SIGNATURE
  WAYLAND_DISPLAY=$(ls "$runtime" | grep -E '^wayland-[1-9]$')
  export WAYLAND_DISPLAY
  hyprctl monitors
}

audio_node() {
  pw-cli create-node adapter "{ factory.name=support.null-audio-sink node.name=$1 node.description=\"$2\" media.class=$3 audio.position=[FL FR] object.linger=true }"
}

"$python" "$tool/check.py" || fail "isolation check failed"

bus session "$runtime/bus"
bus system /run/dbus/system_bus_socket
for template in bluez5 logind networkmanager upower; do
  "$python" -m dbusmock --system --template "$template" >"$SANDBOX/mock-$template.log" 2>&1 &
done
"$python" "$tool/mocks/phone.py" >"$SANDBOX/mock-phone.log" 2>&1 &

pipewire >"$SANDBOX/audio.log" 2>&1 &
wait_for test -S "$runtime/pipewire-0"
wireplumber >>"$SANDBOX/audio.log" 2>&1 &
pipewire-pulse >>"$SANDBOX/audio.log" 2>&1 &

mkdir -p /tmp/labwc /tmp/mpd /tmp/music "$HOME/.cache" "$HOME/.local/share/mpd"
rm -f "$HOME/.local/state/quickshell/notifications.db"*
sed "s|@HOME@|$HOME|" "$tool/mpd.conf" >/tmp/mpd/mpd.conf
for track in 1 2 3; do
  ffmpeg -loglevel error -f lavfi -i "sine=$((track * 220)):d=120" -metadata title="Track $track" -metadata artist="Mock Artist" -metadata album="Mock Album" "/tmp/music/track-$track.flac" &
done

mkdir -p "$HOME"/{Desktop,Documents,Downloads,Music,Pictures}
printf '{"slots":["%s/Documents"]}' "$HOME" >"$HOME/.local/state/quickshell/explorer.json"
printf 'Sample note\n' >"$HOME/Documents/notes.txt"
printf 'name,count\nfirst,1\nsecond,2\n' >"$HOME/Documents/table.csv"
ffmpeg -loglevel error -f lavfi -i testsrc=size=640x360 -frames:v 1 "$HOME/Pictures/test card.png" &

WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDER_DRM_DEVICE=$SANDBOX_NODE "$SANDBOX_DEPS/bin/labwc" -C /tmp/labwc >"$SANDBOX/labwc.log" 2>&1 &
wait_for test -S "$runtime/wayland-0"
WAYLAND_DISPLAY=wayland-0 AQ_DRM_DEVICES=$SANDBOX_NODE Hyprland -c "$tool/hyprland.lua" >"$SANDBOX/hyprland.log" 2>&1 &
wait_for compositor_ready
hyprctl output create headless eDP-1 >/dev/null
hyprctl output create headless HDMI-A-1 >/dev/null
for monitor in $(hyprctl monitors all -j | jq -r '.[].name' | grep -vE '^(eDP-1|HDMI-A-1)$'); do
  hyprctl output remove "$monitor" >/dev/null
done

wait_for mocks_ready
"$python" "$tool/mocks/device.py" seed || fail "could not add the simulated devices"
audio_node mock_speaker "Mock Speaker" Audio/Sink >/dev/null 2>&1
audio_node mock_headset "Mock Headset" Audio/Sink >/dev/null 2>&1
audio_node mock_mic "Mock Mic" Audio/Source/Virtual >/dev/null 2>&1
wait_for test -s /tmp/music/track-3.flac
mpd --no-daemon /tmp/mpd/mpd.conf >"$SANDBOX/mpd.log" 2>&1 &

export -p >"$SANDBOX/env"
source "$tool/lib.sh"
start_shell || fail "the shell did not start: $(tail -n 5 "$SANDBOX/shell.log")"
mpc -q update
touch "$SANDBOX/ready"
sleep "$SANDBOX_SECONDS"
