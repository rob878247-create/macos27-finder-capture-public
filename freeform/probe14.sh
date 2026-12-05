#!/bin/bash
# Fourteenth Freeform probe: verify the color-guided Welcome dismissal and
# the clean-board prepare used by the static and animation harnesses.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
[ -x "$TOOLS/uiclick" ] || TOOLS="$ROOT/tools"
OUT="$ROOT/out/probe14"
META="$ROOT/out/_meta_probe14"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe14.log") 2>&1

echo "=== FREEFORM PROBE14 $(date -u) ==="
sw_vers
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
sleep 1
defaults write com.apple.dock autohide -bool true >/dev/null 2>&1 || true
defaults write com.apple.dock show-recents -bool false >/dev/null 2>&1 || true
killall Dock >/dev/null 2>&1
sleep 1

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
drag() { "$TOOLS/uiclick" drag "$1" "$2" "$3" "$4" >/dev/null 2>&1; }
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
show_sidebar() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "View" of menu bar 1
  delay 0.3
  if exists menu item "Show Sidebar" of menu 1 of menu bar item "View" of menu bar 1 then
    click menu item "Show Sidebar" of menu 1 of menu bar item "View" of menu bar 1
  else
    key code 53
  end if
end tell
APPLESCRIPT
  sleep 0.7
}
snap() {
  screencapture -x "$OUT/$1.full.png"
  "$TOOLS/winlist" > "$META/winlist_$1.txt" 2>&1
  echo "--- snap $1 geom=$(welcome_geom) card=$(card_geom) ---"
}
source "$ROOT/onboarding.sh"

open -a Freeform
sleep 5
snap 00_launch
echo "welcome_geom=[$(welcome_geom)]"
echo "cyan=[$(find_cyan_button)]"
dismiss_welcome
snap 01_after_welcome
dismiss_onboarding
dismiss_icloud
snap 02_clean
normalize_window
show_sidebar
click 330 57; sleep 0.8
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 03_renamed
echo "title=[$("$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 && $4!="" {print $4; exit}')]"
menu_click Insert "Drawing"; sleep 1.2
snap 04_drawing
drag 430 300 650 470; sleep 0.8
snap 05_stroke
esc; sleep 0.6
snap 06_esc
echo "=== PROBE14 DONE $(date -u) ==="
