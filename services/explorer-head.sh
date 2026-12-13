#!/usr/bin/env bash
set -u -o pipefail

dir="$1"
count="$2"
hidden="$3"
reverse="$4"

tab=$(printf '\t')
key='
  function sortkey(name, limit,   k, s, n) {
    k = tolower(name)
    s = ""
    while (match(k, /[0-9]+/)) {
      n = substr(k, RSTART, RLENGTH)
      sub(/^0+/, "", n)
      if (n == "") { n = "0" }
      if (length(n) < 12) { n = substr("000000000000", 1, 12 - length(n)) n }
      s = s substr(k, 1, RSTART - 1) n
      k = substr(k, RSTART + RLENGTH)
      if (limit && length(s) >= limit) { return substr(s, 1, limit) }
    }
    s = s k
    return limit ? substr(s, 1, limit) : s
  }'

find -H "$dir" -mindepth 1 -maxdepth 1 -printf '%Y\t%f\n' 2>/dev/null |
  LC_ALL=C gawk -F "$tab" -v OFS="$tab" -v hidden="$hidden" "$key"'
    hidden == "0" && substr($2, 1, 1) == "." { next }
    $2 ~ /[\200-\377]/ { print ($1 == "d" ? "0" : "1"), "", $2, "x"; next }
    { print ($1 == "d" ? "0" : "1"), sortkey($2, 24), $2, "" }' |
  LC_ALL=C sort -t "$tab" -k1,1 -k2,2"$reverse" |
  LC_ALL=C gawk -F "$tab" -v count="$count" '
    $4 == "x" { print; next }
    !done && taken < count { taken++; print; last = $1 FS $2; next }
    !done && $1 FS $2 == last { print; next }
    { done = 1 }' |
  LC_ALL=C.UTF-8 gawk -F "$tab" -v OFS="$tab" "$key"'{ print $1, sortkey($3, 0), $3 }' |
  LC_ALL=C sort -t "$tab" -k1,1 -k2,2"$reverse" -k3,3 |
  head -n "$count" |
  cut -f3 |
  sed 's|^|./|' |
  (cd "$dir" && xargs -r -d '\n' sh -c 'exec find -P "$@" -maxdepth 0 -printf "%y\t%Y\t%l\t%s\t%T@\t%m\t%U\t%G\t%f\n"' sh)
