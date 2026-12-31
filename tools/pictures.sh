#!/usr/bin/env bash
# Takes pictures of the game on a computer without a screen, to see what a change looks like.
#   tools/pictures.sh ui menu,spells,reward   menus and places; the names are at the top of tests/preview_ui.gd
#   tools/pictures.sh hits treant,widow       numbers and words over whoever is hit
#   tools/pictures.sh hits treant,menus       that boss with the menus open
# They show the game as on an iPhone. For a window on a computer: SIZE=1572x723 tools/pictures.sh ...
cd "$(dirname "$0")/.." || exit 2
if [ $# -ne 2 ] || [ ! -f "tests/preview_$1.tscn" ]; then
  sed -n '2,7s/^# \{0,1\}//p' "$0"
  exit 2
fi
source tools/godot.sh || exit 2

if ! command -v xvfb-run > /dev/null; then
  sudo=sudo
  [ "$(id -u)" -eq 0 ] && sudo=
  { $sudo apt-get update && $sudo apt-get install -y xvfb xauth libgl1 libgl1-mesa-dri libegl1 libxcursor1 libxinerama1 libxrandr2 libxi6 libxkbcommon0 libfontconfig1; } > /tmp/wish-hero-apt.txt 2>&1 || { echo "error: no screen to draw on, see /tmp/wish-hero-apt.txt" >&2; exit 2; }
fi

out="${OUT:-/tmp/wish-hero-pictures}"
mkdir -p "$out"
phone=--phone
[ -z "${SIZE:-}" ] || phone=
log="$out/log.txt"
timeout 300 xvfb-run -a -s "-screen 0 2800x1400x24" "$GODOT" --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution "${SIZE:-2622x1206}" "res://tests/preview_$1.tscn" -- "--out=$out" "--only=$2" $phone > "$log" 2>&1
grep -E "SCRIPT ERROR|Parse Error|isn't in this version" -A 1 "$log" | head -n 20
ls "$out"/*.png
