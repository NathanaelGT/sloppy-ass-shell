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

if [ "$kind" = font ]; then
  name=$(fc-query -f '%{family[0]} %{style[0]}\n' "$src" 2>/dev/null | head -n 1)
  glyphs=$(fc-query -f '%{charset}\n' "$src" 2>/dev/null | head -n 1 | awk '{
    for (i = 1; i <= NF && n < 60; i++) {
      split($i, range, "-")
      lo = strtonum("0x" range[1])
      hi = range[2] == "" ? lo : strtonum("0x" range[2])
      if (lo <= 97 && hi >= 97) { latin = 1 }
      for (c = (lo < 33 ? 33 : lo); c <= hi && n < 60; c++) {
        if (c < 127 || c > 160) { printf "\\U%08x", c; n++ }
      }
    }
    if (latin) { print "latin" }
  }')
  if [ "${glyphs%latin}" != "$glyphs" ] || [ -z "$glyphs" ]; then
    lines=("ABCDEFGHIJKLMNOPQRSTUVWXYZ" "abcdefghijklmnopqrstuvwxyz" "0123456789 .,;:!?&@#\$%%*()[]{}")
    sample="The quick brown fox jumps over the lazy dog"
  else
    printf -v chars "$glyphs"
    lines=("${chars:0:20}" "${chars:20:20}" "${chars:40:20}")
    sample="${chars:0:20}"
  fi
  label_font=$(fc-match -f '%{file}' 'Noto Sans')
  unit=$((height / 50))
  x=$((unit * 2))
  args=(-font "$label_font" -fill '#a6adc8' -pointsize $((unit * 3 / 2)) -annotate "+$x+$((unit * 2))" "${name:-${src##*/}}" -font "$src" -fill '#cdd6f4')
  y=$((unit * 3))
  for line in "${lines[@]}"; do
    y=$((y + unit * 15 / 4))
    args+=(-pointsize "$((unit * 5 / 2))" -annotate "+$x+$y" "$line")
  done
  y=$((y + unit * 2))
  for size in $((unit * 3 / 2)) $((unit * 2)) $((unit * 3)) $((unit * 4)); do
    y=$((y + size * 3 / 2))
    args+=(-pointsize "$size" -annotate "+$x+$y" "$sample")
  done
  magick -size "${width}x${height}" xc:none "${args[@]}" -quality 90 "webp:$out" || exit
  echo 1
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
