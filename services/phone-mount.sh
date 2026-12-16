#!/usr/bin/env bash
set -uo pipefail

id=$1
name=$2
sftp=(busctl --user call org.kde.kdeconnect "/modules/kdeconnect/devices/$id/sftp" org.kde.kdeconnect.device.sftp)
links=$HOME/Phones/$name

point=$("${sftp[@]}" mountPoint) || exit 1
point=${point#s \"}
point=${point%\"}

healthy() {
  timeout 5 ls "$point/storage" >/dev/null 2>&1
}

if ! healthy; then
  if grep -qF " $point " /proc/self/mounts; then
    fusermount3 -u "$point" || fusermount3 -uz "$point"
  fi
  [[ $("${sftp[@]}" mountAndWait) == "b true" ]] && healthy || exit 1
fi

mkdir -p "$links"
declare -A wanted=()
while IFS=$'\t' read -r path label; do
  [[ $path == */storage/emulated/0 ]] && label=Internal
  label=${label//\//_}
  wanted[$label]=1
  ln -sfn "$path" "$links/$label"
done < <(busctl --user -j call org.kde.kdeconnect "/modules/kdeconnect/devices/$id/sftp" org.kde.kdeconnect.device.sftp getDirectories |
  jq -r '.data[0] | to_entries[] | [.key, .value.data] | @tsv')

for link in "$links"/*; do
  [[ -L $link && -z ${wanted[${link##*/}]:-} ]] && rm -- "$link"
done
exit 0
