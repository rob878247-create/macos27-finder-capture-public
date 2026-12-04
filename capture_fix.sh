#!/bin/bash
# Targeted capture v5: context menu on the trashed file itself (first list row).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/fix.log"
mkdir -p "$OUT/02_Context" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== FIX5 START $(date -u) theme=$THEME ==="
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
  done
  return 1
}

osascript -e 'tell application "Finder" to open trash'
sleep 1.5
osascript -e 'tell application "Finder" to set bounds of window "Trash" to {200, 150, 700, 500}'
sleep 1
osascript -e 'tell application "System Events" to keystroke "2" using command down' >/dev/null 2>&1
sleep 1

FOUND=0
for y in 262 270 278 286 294 302; do
  for x in 380 440 500 560; do
    rclick "$x" "$y" || continue
    RECT=$(menu_rect)
    IFS=',' read -r rx ry rw rh <<< "$RECT"
    echo "PROBE $x,$y rect=$RECT"
    if [ "$rw" -ge 170 ] && [ "$rh" -ge 220 ]; then
      echo "ITEM OK $x,$y rect=$RECT"
      screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "$OUT/02_Context/Trash_Item.png"
      FOUND=1
      break 2
    fi
    esc; sleep 0.3
  done
done
[ "$FOUND" = "0" ] && echo "ITEM FAIL"
esc; sleep 0.3
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1
echo "=== FIX5 DONE $(date -u) ==="
