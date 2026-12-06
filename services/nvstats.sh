#!/usr/bin/env bash
query=$(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,power.draw,memory.used,memory.total,clocks.sm,clocks.max.sm,pstate,name --format=csv,noheader 2>/dev/null | head -n1)
ratio=$(echo "$query" | awk -F',' '
  {
    cur = $6
    max = $7
    gsub(/[^0-9.]/, "", cur)
    gsub(/[^0-9.]/, "", max)
    print (cur != "" && max > 0) ? cur / max : 1
  }
')

nvidia-smi pmon -c 1 -s um 2>/dev/null | awk -v ratio="${ratio:-1}" '
  NR == 1 {
    for (i = 2; i <= NF; i++) {
      c = $i
      if (c == "sm") {
        smc = i - 1
      }
      if (c == "fb") {
        fbc = i - 1
      }
    }
    next
  }
  $1 !~ /^#/ && $2 ~ /^[0-9]+$/ && smc > 0 {
    u = ($smc ~ /^[0-9.]+$/) ? $smc * ratio : -1
    m = (fbc > 0 && $fbc ~ /^[0-9.]+$/) ? $fbc * 1024 : -1
    print "N\t" $2 "\t" u "\t" m
  }
'
[ -n "$query" ] && echo "$query" | awk -F',' -v ratio="${ratio:-1}" '
  {
    for (i = 1; i <= 5; i++) {
      gsub(/[^0-9.]/, "", $i)
    }
    clock = $6
    gsub(/^ +| +$/, "", clock)
    pstate = $8
    gsub(/^ +| +$/, "", pstate)
    name = $9
    for (i = 10; i <= NF; i++) {
      name = name "," $i
    }
    gsub(/^ +| +$/, "", name)
    print "D\t" $1 * ratio "\t" $2 + 0 "\t" $3 + 0 "\t" $4 + 0 "\t" $5 + 0 "\t" clock "\t" name "\t" pstate
  }
'
