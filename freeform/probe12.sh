#!/bin/bash
# Twelfth Freeform probe: dismiss the full-window Welcome screen, then find
# the reliable way out of drawing mode.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
OUT="$ROOT/out/probe12"
META="$ROOT/out/_meta_probe12"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe12.log") 2>&1

echo "=== FREEFORM PROBE12 $(date -u) ==="
sw_vers
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
sleep 1.5
defaults write com.apple.UniversalAccess reduceMotion -bool false >/dev/null 2>&1 || true
defaults write com.apple.screencapture showCursor -bool true >/dev/null 2>&1 || true
defaults write com.apple.dock autohide -bool true >/dev/null 2>&1
defaults write com.apple.dock show-recents -bool false >/dev/null 2>&1
killall Dock >/dev/null 2>&1
sleep 1.5

DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}'); SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
echo "SCREEN ${SW}x${SH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
drag() { "$TOOLS/uiclick" drag "$1" "$2" "$3" "$4" >/dev/null 2>&1; }
snap() { screencapture -x "$OUT/$1.full.png"; "$TOOLS/winlist" > "$META/winlist_$1.txt" 2>&1; echo "--- snap $1 ---"; }
card_geom() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=400 && a[3]<=600 && a[4]>=450) {print $5; exit}}'
}
menu_click() {
  local menu="$1" item="$2"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$item" of menu 1 of menu bar item "$menu" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.6
}
normalize_window() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    set position of front window to {12, 31}
    set size of front window to {1000, 677}
  end try
end tell
APPLESCRIPT
  sleep 0.6
}

open -a Freeform
sleep 5
snap 00_launch
click 512 716; sleep 2; snap 01_welcome1
click 512 716; sleep 2; snap 02_welcome2

g=$(card_geom)
echo "card after welcome: [$g]"
if [ -n "$g" ]; then
  IFS=, read -r x y w h <<< "$g"
  click $((x + w - 85)) $((y + h - 25)); sleep 1.2
fi
snap 03_card
click 668 668; sleep 1.0
click 512 665; sleep 1.0
snap 04_after_cards
sleep 3
snap 05_settled

normalize_window
snap 06_normalized

# rename
click 700 300; sleep 0.4
click 330 57; sleep 1.0
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 07_renamed

# drawing mode
echo "=== DRAWING ==="
menu_click Insert "Drawing"; sleep 1.2
snap 08_drawing
drag 430 300 650 470; sleep 0.8
snap 09_stroke
osascript -e 'tell application "System Events" to keystroke "z" using command down' >/dev/null 2>&1
sleep 0.6
snap 10_undo
esc; sleep 0.5
snap 11_esc
click 620 673; sleep 0.8
snap 12_select_tool
esc; sleep 0.5
snap 13_esc2
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
sleep 0.8
snap 14_deleted
click 700 300; sleep 0.5
snap 15_canvas
menu_click Insert "Drawing"; sleep 1.0
snap 16_menu_drawing
esc; sleep 0.5
click 700 300; sleep 0.5
snap 17_final

echo "=== PROBE12 DONE $(date -u) ==="
