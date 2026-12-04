#!/bin/bash
# Targeted capture v3:
#  - Trash window background menu: Sort By and View submenus (hover, verified growth)
#  - context menu on an item inside Trash (Put Back / Delete Immediately ...)
#  - Quick Actions submenu on a PNG (bottom of File menu) and on a folder
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/fix.log"
mkdir -p "$OUT/02_Context" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== FIX3 START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1.5

mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'context menu demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
screencapture -x -R100,100,480,320 "$HOME/FinderCaptureDemo/Sample.png" >/dev/null 2>&1

osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1
sleep 0.8

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; }
key() { osascript -e "tell application \"System Events\" to key code $1" >/dev/null 2>&1; }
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
  echo "NOMENU $x,$y"
  return 1
}

shot_rect() { # $1 file, $2 rect
  local rx ry rw rh
  IFS=',' read -r rx ry rw rh <<< "$2"
  screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "$1"
}

grew() { # $1 old rect, $2 new rect
  local ax ay aw ah bx by bw bh
  IFS=',' read -r ax ay aw ah <<< "$1"
  IFS=',' read -r bx by bw bh <<< "$2"
  [ -z "$bw" ] && return 1
  [ "$bw" -gt $((aw+20)) ] || [ $((bw*bh)) -gt $((aw*ah+4000)) ]
}

# Hover a row at dy from the menu top; retry a few offsets until the union grows.
hover_sub() { # $1 base, $2 name, $3 cx, $4 cy, $5 dy
  local base="$1" name="$2" cx="$3" cy="$4" dy="$5" rect r2 d
  rclick "$cx" "$cy" || return
  rect=$(menu_rect)
  IFS=',' read -r rx ry rw rh <<< "$rect"
  for d in "$dy" $((dy+5)) $((dy-5)) $((dy+10)) $((dy-10)); do
    "$ROOT/uiclick" move "$((rx+80))" "$((ry+d))" >/dev/null 2>&1
    sleep 2.2
    r2=$(menu_rect)
    if grew "$rect" "$r2"; then
      echo "SUB OK $(basename "$base")__$name dy=$d rect=$r2"
      shot_rect "${base}__${name}.png" "$r2"
      esc; sleep 0.3
      return 0
    fi
    echo "SUB try $(basename "$base") dy=$d no-growth"
  done
  echo "SUB FAIL $(basename "$base")__$name"
  screencapture -x "$META/fix3_$(basename "$base")_$name.full.png"
  esc; sleep 0.3
  return 1
}

# Drive the menu with the keyboard: go to the bottom, step up, press Right.
# Falls back to clicking the highlighted row if the arrow key does nothing.
qa_try() { # $1 base, $2 name, $3 cx, $4 cy, $5 up-steps, $6 capture-parent(0/1)
  local base="$1" name="$2" cx="$3" cy="$4" up="$5" cp="$6" rect r2 i hy
  rclick "$cx" "$cy" || return
  rect=$(menu_rect)
  if [ "$cp" = "1" ]; then shot_rect "$base.png" "$rect"; fi
  for ((i=0; i<25; i++)); do key 125; sleep 0.05; done
  for ((i=0; i<up; i++)); do key 126; sleep 0.12; done
  sleep 0.4
  key 124; sleep 1.4
  r2=$(menu_rect)
  if grew "$rect" "$r2"; then
    echo "QA OK $(basename "$base")__$name rect=$r2"
    shot_rect "${base}__${name}.png" "$r2"
    esc; sleep 0.3
    return 0
  fi
  echo "QA right-key no-growth $(basename "$base"), trying click"
  IFS=',' read -r rx ry rw rh <<< "$rect"
  screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "$META/hl.png"
  hy=$("$ROOT/rowy" "$META/hl.png" "$((rx-8))" "$((ry-8))" 2>/dev/null)
  if [ -n "$hy" ]; then
    echo "QA highlight y=$hy"
    "$ROOT/uiclick" click "$((rx+80))" "$hy" >/dev/null 2>&1
    sleep 1.6
    r2=$(menu_rect)
    if grew "$rect" "$r2"; then
      echo "QA OK(click) $(basename "$base")__$name rect=$r2"
      shot_rect "${base}__${name}.png" "$r2"
      esc; sleep 0.3
      return 0
    fi
  fi
  echo "QA FAIL $(basename "$base")__$name"
  screencapture -x "$META/fix3_$(basename "$base")_$name.full.png"
  esc; sleep 0.3
  return 1
}

# ---------- TRASH ----------
echo "=== TRASH ==="
cp "$HOME/FinderCaptureDemo/Notes.txt" "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e "tell application \"Finder\" to delete POSIX file \"$HOME/FinderCaptureDemo/TrashMe.txt\"" >/dev/null 2>&1
sleep 1
osascript -e 'tell application "Finder" to open trash'
sleep 1.5
osascript -e 'tell application "Finder" to set bounds of window "Trash" to {200, 150, 700, 500}'
sleep 1

# Background menu (empty area below the item).
if rclick 450 440; then
  RECT=$(menu_rect)
  echo "TRASH BG RECT $RECT"
  shot_rect "$OUT/02_Context/Trash_Window.png" "$RECT"
  IFS=',' read -r rx ry rw rh <<< "$RECT"
  echo "TRASH BG h=$rh sortby_dy=$((rh*71/100)) view_dy=$((rh*54/100))"
  hover_sub "$OUT/02_Context/Trash_Window" Sort_By 450 440 $((rh*71/100))
  hover_sub "$OUT/02_Context/Trash_Window" View 450 440 $((rh*54/100))
fi
esc; sleep 0.4

# Item menu (Put Back / Delete Immediately ...). The single item is the first
# row of the list; try a few plausible points until a taller menu appears.
echo "=== TRASH ITEM ==="
for pos in "400 250" "400 270" "350 250" "450 260" "400 230"; do
  set -- $pos
  rclick "$1" "$2" || continue
  RECT=$(menu_rect)
  IFS=',' read -r rx ry rw rh <<< "$RECT"
  echo "TRASH ITEM try $1,$2 rect=$RECT h=$rh"
  if [ "$rh" -gt 180 ]; then
    echo "TRASH ITEM OK rect=$RECT"
    shot_rect "$OUT/02_Context/Trash_Item.png" "$RECT"
    break
  fi
  esc; sleep 0.3
done
esc; sleep 0.3

# ---------- PNG QUICK ACTIONS ----------
echo "=== PNG QUICK ACTIONS ==="
open "$HOME/FinderCaptureDemo"
sleep 1.8
DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}')
SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
WX=$((SW/10)); WY=$((SH/10)); WW=$((SW*3/5)); WH=$((SH*3/4))
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}"
osascript -e 'tell application "Finder" to activate'
sleep 1
osascript -e 'tell application "System Events" to keystroke "2" using command down'
sleep 1
ROW=$(osascript "$ROOT/find_row.applescript" "Sample.png" log 2>/dev/null)
echo "PNG ROW [$ROW]"
if [ -n "$ROW" ]; then
  PX=$(printf '%s' "$ROW" | awk -F',' '{print $1+$3/2}')
  PY=$(printf '%s' "$ROW" | awk -F',' '{print $2+$4/2}')
  qa_try "$OUT/02_Context/File_PNG" Quick_Actions "$PX" "$PY" 0 1
fi
esc; sleep 0.3

# ---------- FOLDER QUICK ACTIONS ----------
echo "=== FOLDER QUICK ACTIONS ==="
ROW=$(osascript "$ROOT/find_row.applescript" "Archive" log 2>/dev/null)
echo "FOLDER ROW [$ROW]"
if [ -n "$ROW" ]; then
  FX=$(printf '%s' "$ROW" | awk -F',' '{print $1+$3/2}')
  FY=$(printf '%s' "$ROW" | awk -F',' '{print $2+$4/2}')
  qa_try "$OUT/02_Context/Folder" Quick_Actions "$FX" "$FY" 3 0
fi
esc; sleep 0.3
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1

echo "=== FIX3 DONE $(date -u) ==="
