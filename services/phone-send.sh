#!/usr/bin/env bash
set -uo pipefail

id=$1
image=$2
shift 2

stash=${XDG_RUNTIME_DIR:-/tmp}/quickshell-phone-send
status=0
for url in "$@"; do
  if [[ $url == blob:* || $url == data:* ]]; then
    echo "cannot send browser-only link: ${url:0:80}" >&2
    status=1
    continue
  fi
  if [[ -n $image && ( $url =~ ^https?:// || $url == "$stash"/drop-* ) ]]; then
    mkdir -p "$stash"
    find "$stash" -mindepth 1 -maxdepth 1 -mmin +60 -exec rm -rf {} +
    dir=$(mktemp -d "$stash/XXXXXX")
    target=$dir/${image//\//_}
    if [[ $url == "$stash"/drop-* ]]; then
      mv "$url" "$target" || { status=1; continue; }
    elif ! curl -fsSL --max-time 60 -o "$target" "$url"; then
      status=1
      continue
    fi
    url=$target
  fi
  kdeconnect-cli --share "$url" -d "$id" >/dev/null || status=1
done
exit $status
