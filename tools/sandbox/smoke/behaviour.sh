locked_is() {
  [[ $(shell locked) == "$1" ]]
}

action_logged() {
  actions | grep -qE "$1"
}

nothing_logged() {
  ! action_logged "$1"
}

focus_screen eDP-1
open_panel network
check "wifi connected" until_true field_is wifiState .connected HomeNet
device wifi join Neighbour
check "wifi follows a new connection" until_true field_is wifiState .connected Neighbour
close_panel

open_panel devices
device phone battery 9
q devicesRefresh >/dev/null
check "phone card" until_true field_is devicesState '[.. | objects | select(.name? == "Mock Phone")] | length > 0' true
close_panel

mouse move:1736,20 wait:150 click
check "mouse click opens bluetooth" until_true panel_is_open bluetooth eDP-1
close_panel

shell launcher
sleep 0.8
keys kitty
check "typing reaches the launcher" until_true field_is launcherState .query kitty
close_panel

q osdShow >/dev/null
check "volume popup shows" until_true field_is osdState .shown true eDP-1
check "volume popup hides" until_true field_is osdState .windowVisible false eDP-1

focus_screen HDMI-A-1
q osdShowOn eDP-1 >/dev/null
check "targeted popup shows on its screen" until_true field_is osdState .shown true eDP-1
check "targeted popup ignores focused screen" until_true field_is osdState .shown false HDMI-A-1
check "targeted popup hides" until_true field_is osdState .windowVisible false eDP-1
focus_screen eDP-1

notify-send -u low Smoke "Banner test"
check "notification banner" until_true field_is bannerState .present true

shell lock
check "locks" until_true locked_is true
q lockAttempt wrong >/dev/null
check "wrong password is refused" until_true field_is lockState .attempts 1
check "still locked" locked_is true
q lockAttempt test >/dev/null
check "right password unlocks" until_true locked_is false

shell power
sleep 0.8
shot power
keys -P F4 -s 200 -p F4
sleep 0.5
check "short press does not reboot" nothing_logged reboot
keys -P F4 -s 1200 -p F4
check "held reboot runs" until_true action_logged '^hyprshutdown .*reboot'
shell power
sleep 0.8
keys -P F5 -s 1200 -p F5
check "held shutdown runs" until_true action_logged '^hyprshutdown .*poweroff'
shell power
sleep 0.8
keys -P F3 -s 1200 -p F3
check "held suspend runs" until_true action_logged '^systemctl suspend'
check "suspend locks first" until_true locked_is true
device sleep
device wake
q lockAttempt test >/dev/null
check "unlocks after waking" until_true locked_is false
