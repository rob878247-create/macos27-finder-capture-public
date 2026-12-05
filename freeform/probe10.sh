#!/bin/bash
# Tenth Freeform probe: why the board title rename is lost, and which click
# sequence reliably enters the title field.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
THEME="${THEME:-light}"
OUT="$ROOT/out/probe10"
META="$ROOT/out/_meta_probe10"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe10.log") 2>&1

echo "=== FREEFORM PROBE10 $(date -u) theme=$THEME ==="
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

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
esc2() { esc; esc; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
dbl() { "$TOOLS/uiclick" dblclick "$1" "$2" >/dev/null 2>&1; }
right() { "$TOOLS/uiclick" right "$1" "$2" >/dev/null 2>&1; }

snap() {
  screencapture -x "$OUT/$1.full.png"
  "$TOOLS/winlist" > "$META/winlist_$1.txt" 2>&1
  echo "--- snap $1 ---"
}

title_ocr() {
  local name="$1"
  screencapture -x -R"260,38,230,40" "$OUT/title_$name.png"
  echo "--- title OCR $name ---"
  "$TOOLS/menutext" "$OUT/title_$name.png" 0 0 230 40 2>&1 || true
}

focused() {
  echo "--- focused $1 ---"
  osascript <<'APPLESCRIPT' 2>&1
tell application "System Events" to tell process "Freeform"
  try
    set e to value of attribute "AXFocusedUIElement"
    set r to role of e
    set d to description of e
    set v to value of e
    return "role=" & r & " desc=" & d & " value=" & v
  on error err
    return "focused error: " & err
  end try
end tell
APPLESCRIPT
}

card_geom() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=400 && a[3]<=600 && a[4]>=450) {print $5; exit}}'
}
close_card() {
  local g x y w h
  g=$(card_geom)
  [ -z "$g" ] && { esc; sleep 0.4; return; }
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of front window
  on error
    try
      click button "Continue" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
  sleep 1.0
  g=$(card_geom)
  if [ -n "$g" ]; then
    IFS=, read -r x y w h <<< "$g"
    click $((x + w - 85)) $((y + h - 25)); sleep 1.0
    g=$(card_geom)
  fi
  if [ -n "$g" ]; then
    IFS=, read -r x y w h <<< "$g"
    click $((x + w / 2)) $((y + h - 25)); sleep 1.0
  fi
  esc; sleep 0.4
}
dismiss_onboarding() {
  local i g x y w h
  for i in 1 2 3 4 5 6 7 8; do
    osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of front window
  on error
    try
      click button "Continue" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
    sleep 1.0
    g=$(card_geom)
    if [ -n "$g" ]; then
      IFS=, read -r x y w h <<< "$g"
      click $((x + w - 85)) $((y + h - 25)); sleep 1.0
      g=$(card_geom)
      if [ -n "$g" ]; then
        IFS=, read -r x y w h <<< "$g"
        click $((x + w / 2)) $((y + h - 25)); sleep 1.0
      fi
    fi
    sleep 3.0
    g=$(card_geom)
    [ -z "$g" ] && break
  done
}
dismiss_icloud() {
  local i
  for i in 1 2 3; do
    osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Not Now" of front window
  on error
    try
      click button "Not Now" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
    click 512 441
    sleep 1.4
  done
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
  sleep 0.6
}

# ---------------------------------------------------------------- prepare
echo "=== PREPARE ==="
open -a Freeform
sleep 4
click $((SW/2)) $((SH-95)); sleep 3
dismiss_onboarding
dismiss_icloud
click 700 300; sleep 0.8
click $((SW/2)) 443; sleep 1.4
esc2
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "OK" of front window
  end try
end tell
APPLESCRIPT
sleep 0.5
close_card
normalize_window
dismiss_onboarding
dismiss_icloud
sleep 15
dismiss_onboarding
dismiss_icloud
show_sidebar
sleep 1.0

snap 01_before
title_ocr 01_before
focused 01_before

# ---------------------------------------------------------------- attempt 1: single click
echo "=== ATTEMPT 1 single click ==="
click 330 57; sleep 1.2
snap 02_click
title_ocr 02_click
focused 02_click
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.5
snap 03_typed
title_ocr 03_typed
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 04_single
title_ocr 04_single

# ---------------------------------------------------------------- attempt 2: double click
echo "=== ATTEMPT 2 double click ==="
dbl 330 57; sleep 1.0
snap 05_dbl
title_ocr 05_dbl
focused 05_dbl
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.5
snap 06_typed
title_ocr 06_typed
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 07_double
title_ocr 07_double

# ---------------------------------------------------------------- attempt 3: click, wait, type without select-all
echo "=== ATTEMPT 3 click + long wait + type ==="
click 330 57; sleep 2.0
focused 08_click
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.5
snap 09_typed
title_ocr 09_typed
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 10_long
title_ocr 10_long

# ---------------------------------------------------------------- attempt 4: click slightly right
echo "=== ATTEMPT 4 click at 350,57 ==="
click 350 57; sleep 1.2
snap 11_click350
title_ocr 11_click350
focused 11_click350
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.5
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
snap 12_350
title_ocr 12_350

# ---------------------------------------------------------------- AX title elements
echo "=== AX WINDOW TITLES ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events" to tell process "Freeform"
  set out to ""
  repeat with w in windows
    try
      set out to out & "window name=" & (name of w) & " role=" & (role of w) & linefeed
      repeat with e in (entire contents of w)
        try
          if role of e is "AXTextField" then
            set out to out & "  textfield name=" & (name of e) & " value=" & (value of e) & " desc=" & (description of e) & linefeed
          end if
        end try
      end repeat
    end try
  end repeat
  return out
end tell
APPLESCRIPT

echo "=== PROBE10 DONE $(date -u) ==="
