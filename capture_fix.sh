#!/bin/bash
# Targeted capture v4: Trash with an item — background menu (View + Sort By
# submenus at verified offsets) and the item context menu.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/fix.log"
mkdir -p "$OUT/02_Context" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== FIX4 START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1.5

mkdir -p "$HOME/FinderCaptureDemo"
printf 'trash item demo\n' > "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1
sleep 0.5
osascript -e "tell application \"Finder\" to delete POSIX file \"$HOME/FinderCaptureDemo/TrashMe.txt\"" >/dev/null 2>&1
sleep 1.2

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; }
menu_rect() { "$ROOT/winlist" --menus 2>/dev/null; }
rclick() {
  local x="$1" y="$2" attempt
  for attempt in 1 2 3; do
    esc; sleep 0.35
    "$ROOT/uiclick" right "$x" "$y" >/dev/null 2>&1
    sleep 0.9
    [ -n "$(menu_rect)" ] && return 0
    echo "RETRY $x,$y attempt=$attempt"
  done
  return 1
}
shot_rect() {
  local rx ry rw rh
  IFS=',' read -r rx ry rw rh <<< "$2"
  screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "$1"
}
grew() {
  local ax ay aw ah bx by bw bh
  IFS=',' read -r ax ay aw ah <<< "$1"
  IFS=',' read -r bx by bw bh <<< "$2"
  [ -z "$bw" ] && return 1
  [ "$bw" -gt $((aw+20)) ] || [ $((bw*bh)) -gt $((aw*ah+4000)) ]
}

hover_sub() { # base name cx cy dy
  local base="$1" name="$2" cx="$3" cy="$4" dy="$5" rect r2 d
  rclick "$cx" "$cy" || return
  rect=$(menu_rect)
  echo "PARENT $(basename "$base") rect=$rect"
  for d in "$dy" $((dy+5)) $((dy-5)) $((dy+10)) $((dy-10)); do
    IFS=',' read -r rx ry rw rh <<< "$rect"
    "$ROOT/uiclick" move "$((rx+80))" "$((ry+d))" >/dev/null 2>&1
    sleep 2.2
    r2=$(menu_rect)
    if grew "$rect" "$r2"; then
      echo "SUB OK $(basename "$base")__$name dy=$d rect=$r2"
      shot_rect "${base}__${name}.png" "$r2"
      esc; sleep 0.3
      return 0
    fi
    echo "SUB try dy=$d no-growth"
  done
  echo "SUB FAIL $(basename "$base")__$name"
  screencapture -x "$META/fix4_$(basename "$base")_$name.full.png"
  esc; sleep 0.3
  return 1
}

osascript -e 'tell application "Finder" to open trash'
sleep 1.5
osascript -e 'tell application "Finder" to set bounds of window "Trash" to {200, 150, 700, 500}'
sleep 1

# Background menu with an item present (8 rows, h=224): View then Sort By.
if rclick 450 440; then
  RECT=$(menu_rect)
  echo "TRASH BG RECT $RECT"
  shot_rect "$OUT/02_Context/Trash_Window_With_Items.png" "$RECT"
  esc; sleep 0.3
  hover_sub "$OUT/02_Context/Trash_Window" View 450 440 89
  hover_sub "$OUT/02_Context/Trash_Window" Sort_By 450 440 137
fi
esc; sleep 0.4

# Item context menu: switch to list view, then probe points on the first row.
echo "=== TRASH ITEM ==="
osascript -e 'tell application "System Events" to keystroke "2" using command down' >/dev/null 2>&1
sleep 1
FOUND=0
for y in 240 255 270 285 300; do
  for x in 400 460 520; do
    rclick "$x" "$y" || continue
    RECT=$(menu_rect)
    IFS=',' read -r rx ry rw rh <<< "$RECT"
    echo "ITEM probe $x,$y rect=$RECT h=$rh"
    if [ "$rh" -gt 200 ]; then
      echo "ITEM OK $x,$y rect=$RECT"
      shot_rect "$OUT/02_Context/Trash_Item.png" "$RECT"
      FOUND=1
      break 2
    fi
    esc; sleep 0.3
  done
done
[ "$FOUND" = "0" ] && echo "ITEM FAIL"
esc; sleep 0.3
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1

echo "=== FIX4 DONE $(date -u) ==="
