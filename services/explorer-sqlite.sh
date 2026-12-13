#!/usr/bin/env bash
set -o pipefail

uri=${1//%/%25}
uri=${uri//\?/%3f}
uri=${uri//#/%23}
uri="file:$uri?immutable=1"
fs=$'\x1f'
rs=$'\x1e'
budget_us=3000000

query() {
  sqlite3 -readonly -batch -noheader -separator "$fs" -newline "$rs" "$uri" "$1"
}

list=$(query "select type, name, coalesce((select wr from pragma_table_list l where l.schema = 'main' and l.name = s.name), 0), (select json_group_array(json_object('name', name, 'pk', pk, 'type', type)) from pragma_table_info(s.name)) from sqlite_schema s where type in ('table', 'view') and name not like 'sqlite_%' order by type = 'view', name collate nocase") || exit 1

start=${EPOCHREALTIME/./}
while IFS="$fs" read -r -d "$rs" type name wr columns; do
  left=$((budget_us - (${EPOCHREALTIME/./} - start)))
  count=-1
  if [ "$left" -gt 0 ]; then
    count=$(timeout "$((left / 1000000)).$(printf %06d $((left % 1000000)))" sqlite3 -readonly -batch -noheader "$uri" "select count(*) from \"${name//\"/\"\"}\"") || count=-1
  fi
  printf '%s%s%s%s%s%s%s%s%s%s' "$type" "$fs" "$name" "$fs" "${count:--1}" "$fs" "$wr" "$fs" "$columns" "$rs"
done <<<"$list"
