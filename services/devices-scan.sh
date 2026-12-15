#!/usr/bin/env bash
set -uo pipefail

declare -A names types levels percents charging

for dev in /sys/class/input/input*; do
  [[ $(<"$dev/id/bustype") == 0003 ]] || continue
  phys=$(<"$dev/phys")
  name=$(<"$dev/name")
  [[ -n $phys && $name != *Receiver* ]] || continue

  supply=""
  if [[ $phys =~ /input[0-9]+:[0-9]+$ ]]; then
    key=$phys
    supply=$(ls "$dev/device/power_supply" 2>/dev/null | head -n1)
    [[ -n $supply ]] || continue
  else
    key=${phys%/input*}
  fi

  if [[ -z ${names[$key]:-} || ${#name} -lt ${#names[$key]} ]]; then
    names[$key]=$name
  fi
  if compgen -G "$dev/mouse*" >/dev/null; then
    types[$key]=mouse
  elif (((16#$(<"$dev/capabilities/ev") >> 17) & 1)) && [[ ${types[$key]:-} != mouse ]]; then
    types[$key]=keyboard
  fi

  if [[ -n $supply ]]; then
    ps=/sys/class/power_supply/$supply
    [[ $(cat "$ps/status" 2>/dev/null) == Charging ]] && charging[$key]=true
    level=$(cat "$ps/capacity_level" 2>/dev/null)
    if [[ -r $ps/capacity ]]; then
      percents[$key]=$(<"$ps/capacity")
    elif [[ -n $level && $level != Unknown ]]; then
      levels[$key]=$level
    fi
  fi
done

for key in "${!names[@]}"; do
  printf 'input\t%s\t%s\t%s\t%s\t%s\t%s\n' "$key" "${names[$key]}" "${types[$key]:-other}" "${levels[$key]:-}" "${percents[$key]:--1}" "${charging[$key]:-false}"
done

prop() {
  busctl --user get-property org.kde.kdeconnect "$1" "$2" "$3" 2>/dev/null | cut -d' ' -f2-
}

ids=$(busctl --user call org.kde.kdeconnect /modules/kdeconnect org.kde.kdeconnect.daemon devices bb true true 2>/dev/null) || exit 0
read -ra words <<<"$ids"
for id in "${words[@]:2}"; do
  id=${id//\"/}
  path=/modules/kdeconnect/devices/$id
  name=$(prop "$path" org.kde.kdeconnect.device name)
  type=$(prop "$path" org.kde.kdeconnect.device type)
  charge=$(prop "$path/battery" org.kde.kdeconnect.device.battery charge)
  charging=$(prop "$path/battery" org.kde.kdeconnect.device.battery isCharging)
  name=${name#\"}
  type=${type#\"}
  printf 'phone\t%s\t%s\t%s\t%s\t%s\n' "$id" "${name%\"}" "${type%\"}" "${charge:--1}" "${charging:-false}"
done
