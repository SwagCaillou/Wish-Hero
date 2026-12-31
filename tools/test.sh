#!/usr/bin/env bash
# Tests the game on Linux, for example in a cloud chat. Gets Godot the first time.
#   tools/test.sh               everything, side by side
#   tools/test.sh words menus   only these parts; they're listed at the top of tests/test_battle.gd
cd "$(dirname "$0")/.." || exit 2
source tools/godot.sh || exit 2

parts=("$@")
[ $# -gt 0 ] || parts=(checks moves menus book words map shop journey)
out="$(mktemp -d)"
for part in "${parts[@]}"; do
  timeout 400 "$GODOT" --headless --path . --fixed-fps 60 --quit-after 900000 res://tests/test_battle.tscn -- "--only=$part" > "$out/$part.txt" 2>&1 &
done
wait

failed=0
for part in "${parts[@]}"; do
  if grep -q '^PASSED' "$out/$part.txt" && ! grep -qE 'SCRIPT ERROR|Parse Error' "$out/$part.txt"; then
    echo "$part: ok"
  else
    failed=1
    echo "error: $part has a problem"
    grep -E 'FAIL|SCRIPT ERROR|Parse Error' -A 1 "$out/$part.txt" | head -n 30
    echo "All of it: $out/$part.txt"
  fi
done
exit $failed
