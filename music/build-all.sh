#!/bin/sh
target="$1"
status=0

for dir in */; do
  if [ -f "$dir/Makefile" ]; then
    # This directory also contains music for GBA, SMS and Game Gear.
    if [ "$target" = gbs ] && ! grep -q '/gbs.mk' "$dir/Makefile"; then
      continue
    fi
    echo "➡️ Entering $dir"
    if [ -n "$target" ]; then
      (cd "$dir" && make -s "$target") || { echo "❌ Failed in $dir"; status=1; }
    else
      (cd "$dir" && make -s) || { echo "❌ Failed in $dir"; status=1; }
    fi
  fi
done
exit "$status"
