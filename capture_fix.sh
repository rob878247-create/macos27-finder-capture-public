#!/bin/bash
# Targeted capture: icon-view background menu (all its submenus) and the real
# Trash window menu (bounds taken from the window, not fixed coordinates).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/fix.log"
mkdir -p "$OUT/02_Context" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== FIX START $(date -u) theme=$THEME ==="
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
  echo "NOMENU $x,$y"
}

shot_parent() { # $1 base, $2 rect
  local base="$1" rect="$2" rx ry rw rh
  echo "PARENT $(basename "$base") $rect"
  IFS=',' read -r rx ry rw rh <<< "$rect"
  screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "${base}.png"
}

# Sweep the open menu row by row; every time a submenu window appears, capture
# the union crop and reopen the parent menu to continue cleanly.
scan_submenus() { # $1 base, $2 clickx, $3 clicky
  local base="$1" cx="$2" cy="$3" rect n=0
  for pass in 1 2 3 4 5 6; do
    rect=$(menu_rect)
    [ -z "$rect" ] && { echo "SCAN $(basename "$base") no menu"; return; }
    IFS=',' read -r rx ry rw rh <<< "$rect"
    local found=""
    local top=$((ry+20)) bot=$((ry+rh-20)) y
    for ((y=top; y<=bot; y+=6)); do
      "$ROOT/uiclick" move "$((rx+80))" "$y" >/dev/null 2>&1
      sleep 0.7
      local r2
      r2=$(menu_rect)
      [ -z "$r2" ] && continue
      IFS=',' read -r x2 y2 w2 h2 <<< "$r2"
      if [ "$w2" -gt $((rw+20)) ] || [ $((w2 * h2)) -gt $((rw * rh + 4000)) ]; then
        n=$((n+1))
        echo "SCANHIT $(basename "$base") n=$n y=$y rect=$r2"
        screencapture -x -R"$((x2-8)),$((y2-8)),$((w2+16)),$((h2+16))" "${base}__scan$n.png"
        found=1
        break
      fi
    done
    if [ -z "$found" ]; then
      echo "SCANDONE $(basename "$base") hits=$n"
      return
    fi
    esc; sleep 0.4
    rclick "$cx" "$cy"
  done
  echo "SCANDONE $(basename "$base") hits=$n"
}

# ---------- ICON VIEW ----------
echo "=== ICON VIEW ==="
osascript -e 'tell application "System Events" to keystroke "1" using command down'
sleep 1.2
ICX=$((WX+WW-70)); ICY=$((WY+WH-70))
rclick "$ICX" "$ICY"
RECT=$(menu_rect)
echo "ICON RECT $RECT"
if [ -n "$RECT" ]; then
  shot_parent "$OUT/02_Context/Icon_View" "$RECT"
  IFS=',' read -r ix iy iw ih <<< "$RECT"
  if [ "$ih" -lt 290 ]; then
    echo "ICON WARN height=$ih (not icon view?)"
  fi
  scan_submenus "$OUT/02_Context/Icon_View" "$ICX" "$ICY"
fi
esc; sleep 0.4

# ---------- TRASH ----------
echo "=== TRASH ==="
osascript -e 'tell application "Finder" to open trash'
sleep 1.5
TB=$(osascript -e 'tell application "Finder" to get bounds of window "Trash"' 2>/dev/null)
echo "TRASH BOUNDS [$TB]"
if [ -n "$TB" ]; then
  TX=$(printf '%s' "$TB" | awk -F', *' '{print $1}')
  TY=$(printf '%s' "$TB" | awk -F', *' '{print $2}')
  TR=$(printf '%s' "$TB" | awk -F', *' '{print $3}')
  TBOT=$(printf '%s' "$TB" | awk -F', *' '{print $4}')
  osascript -e "tell application \"Finder\" to set bounds of window \"Trash\" to {200, 150, 700, 500}"
  sleep 1
  TCX=450; TCY=440
  rclick "$TCX" "$TCY"
  RECT=$(menu_rect)
  echo "TRASH RECT $RECT"
  if [ -n "$RECT" ]; then
    shot_parent "$OUT/02_Context/Trash_Window" "$RECT"
    scan_submenus "$OUT/02_Context/Trash_Window" "$TCX" "$TCY"
  fi
  esc; sleep 0.3
fi
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1

# ---------- FOLDER QUICK ACTIONS (centred hover, long wait) ----------
echo "=== FOLDER QUICK ACTIONS ==="
open "$HOME/FinderCaptureDemo"
sleep 1.5
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}"
osascript -e 'tell application "Finder" to activate'
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down'
sleep 0.8
ROW=$(osascript "$ROOT/find_row.applescript" "Archive" log 2>/dev/null)
echo "FOLDER ROW [$ROW]"
if [ -n "$ROW" ]; then
  FX=$(printf '%s' "$ROW" | awk -F',' '{print $1+$3/2}')
  FY=$(printf '%s' "$ROW" | awk -F',' '{print $2+$4/2}')
  rclick "$FX" "$FY"
  RECT=$(menu_rect)
  if [ -n "$RECT" ]; then
    IFS=',' read -r rx ry rw rh <<< "$RECT"
    # Quick Actions is the last-ish item; centre of its row from the parent crop.
    for dy in 360 366 354 372 348 378; do
      "$ROOT/uiclick" move "$((rx+80))" "$((ry+dy))"
      sleep 2.2
      R2=$(menu_rect)
      IFS=',' read -r x2 y2 w2 h2 <<< "$R2"
      if [ "${w2:-0}" -gt $((rw+20)) ] || [ $((w2 * h2)) -gt $((rw * rh + 4000)) ] 2>/dev/null; then
        echo "FOLDERQA OPEN dy=$dy rect=$R2"
        screencapture -x -R"$((x2-8)),$((y2-8)),$((w2+16)),$((h2+16))" "$OUT/02_Context/Folder__Quick_Actions.png"
        break
      fi
      echo "FOLDERQA try dy=$dy no-growth"
    done
    screencapture -x "$META/fix_FolderQA_full.png"
  fi
  esc
fi

echo "=== FIX DONE $(date -u) ==="
