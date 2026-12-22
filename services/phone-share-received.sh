#!/usr/bin/env bash
set -uo pipefail

phone=$1
path=$2
name=${path##*/}
name=${name//&/&amp;}
name=${name//</&lt;}
name=${name//>/&gt;}

action=$(notify-send -a "KDE Connect" -A open=Open -A reveal="Show in Explorer" -- "Received from $phone" "$name")
case $action in
  open) xdg-open "$path" ;;
  reveal) quickshell ipc call shell explorerReveal "$path" ;;
esac
