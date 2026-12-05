#!/bin/bash
# Fifteenth Freeform probe: inspect the shape context-menu item "Change Shape".
# It is not a submenu (no chevron); clicking it opens a shape picker. This probe
# records the picker's window layers so the static harness can crop it exactly.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
[ -x "$TOOLS/uiclick" ] || TOOLS="$ROOT/tools"
OUT="$ROOT/out/probe15"
META="$ROOT/out/_meta_probe15"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe15.log") 2>&1

echo "=== FREEFORM PROBE15 $(date -u) ==="
sw_vers
if [ "${THEME:-light}" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1
defaults write com.apple.dock autohide -bool true >/dev/null 2>&1 || true
defaults write com.apple.dock show-recents -bool false >/dev/null 2>&1 || true
killall Dock >/dev/null 2>&1
sleep 1

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
right() { "$TOOLS/uiclick" right "$1" "$2" >/dev/null 2>&1; }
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
menu_sub() {
  local menu="$1" sub="$2" item="$3"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$item" of menu 1 of menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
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
  echo "--- snap $1 ---"
  cat "$META/winlist_$1.txt"
}
source "$ROOT/onboarding.sh"

open -a Freeform
sleep 5
dismiss_welcome
dismiss_onboarding
dismiss_icloud
snap 00_clean
normalize_window
show_sidebar
click 330 57; sleep 0.8
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0

menu_sub Insert Shape "Rectangle"; sleep 1.0
right 620 380; sleep 0.9
snap 01_shape_menu
osascript "$ROOT/ff_context_capture.applescript" "$OUT/02_shape_menu_crop" "$TOOLS" "" 1024 768 >/dev/null 2>&1

geom=$("$TOOLS/winlist" --menus Freeform 2>/dev/null | head -1)
if [ -z "$geom" ]; then echo "PROBE15 no menu geometry"; exit 0; fi
IFS=, read -r rx ry rw rh <<< "$geom"
echo "menu geom=$geom"

"$TOOLS/menutext" "$OUT/02_shape_menu_crop.png" 0 0 "$rw" "$rh" > "$META/ocr_shape_menu.txt" 2>/dev/null
cat "$META/ocr_shape_menu.txt" | sed 's/^/OCR /'
hit=$(awk -F'\t' '
  function norm(s,  t) {
    t = tolower(s)
    gsub(/9/, "g", t); gsub(/0/, "o", t); gsub(/1/, "l", t)
    gsub(/5/, "s", t); gsub(/4/, "a", t); gsub(/8/, "b", t)
    gsub(/[^a-z0-9]+/, "", t); return t
  }
  { t = norm($3); w = norm("Change Shape"); if (t == w) { print; exit } }
' "$META/ocr_shape_menu.txt")
if [ -z "$hit" ]; then echo "PROBE15 Change Shape row not found"; exit 0; fi
hx=$(printf '%s' "$hit" | cut -f1); hy=$(printf '%s' "$hit" | cut -f2)
echo "PROBE15 click Change Shape at $((rx + hx)),$((ry + hy))"
click $((rx + hx)) $((ry + hy))
sleep 1.8
snap 03_after_change_shape
# Save candidate crops for every window layer the app owns.
osascript "$ROOT/ff_context_capture.applescript" "$OUT/04_change_shape_menu" "$TOOLS" "" 1024 768 >/dev/null 2>&1
for line in $("$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2>=1 && $2<100 {print $2"|"$5}'); do
  layer=${line%%|*}; g=${line#*|}
  echo "PROBE15 overlay layer=$layer geom=$g"
  screencapture -x -R"$g" "$OUT/05_layer_${layer}.png" 2>/dev/null || true
done
# Front window crop as a fallback.
wid=$("$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {print $1; exit}')
[ -n "$wid" ] && screencapture -x -o -l "$wid" "$OUT/06_front.png" 2>/dev/null || true
echo "=== PROBE15 DONE $(date -u) ==="
