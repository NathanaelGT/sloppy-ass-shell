#!/usr/bin/env bash
set -u -o pipefail

kind="$1"
src="$2"
out="$3"
width="$4"
height="$5"
page="${6:-1}"

mkdir -p "${out%/*}" || exit 1

if [ "$kind" = pdf ]; then
  info=$(pdfinfo -f "$page" -l "$page" "$src" 2>/dev/null)
  pages=$(printf '%s\n' "$info" | awk '/^Pages:/ { print $2 }')
  scale=$(printf '%s\n' "$info" | awk -v w="$width" -v h="$height" -v p="$page" '
    $1 == "Page" && $2 == p && $3 == "size:" { pw = $4; ph = $6 }
    $1 == "Page" && $2 == p && $3 == "rot:" { if ($4 % 180) { t = pw; pw = ph; ph = t } }
    END {
      if (pw <= 0 || ph <= 0) { print "-scale-to", (w > h ? w : h); exit }
      if (pw * h > ph * w) { print "-scale-to-x", w, "-scale-to-y", -1 } else { print "-scale-to-x", -1, "-scale-to-y", h }
    }')
  pdftoppm -f "$page" -l "$page" -singlefile $scale "$src" | magick ppm:- -quality 80 "webp:$out" || exit
  echo "${pages:-1}"
  exit
fi

fit="scale='min($width,iw)':'min($height,ih)':force_original_aspect_ratio=decrease"
cover=$(ffprobe -v error -select_streams v -show_entries stream=index:stream_disposition=attached_pic -of csv=p=0 "$src" | awk -F, '$2 == 1 { print $1; exit }')
if [ -n "$cover" ]; then
  exec ffmpeg -v error -nostdin -i "$src" -map "0:$cover" -frames:v 1 -vf "$fit" -c:v libwebp -quality 80 -y "$out"
fi
duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$src")
seek=$(awk -v d="$duration" 'BEGIN { if (d + 0 > 0) { printf "%.2f", d * 0.1 } else { print 0 } }')
exec ffmpeg -v error -nostdin -ss "$seek" -i "$src" -map 0:v:0 -frames:v 1 -vf "thumbnail=24,$fit" -c:v libwebp -quality 80 -y "$out"
