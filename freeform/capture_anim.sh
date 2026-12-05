#!/bin/bash
# Record Freeform UI transitions at 24 fps for one appearance.
# Usage: THEME=light|dark ./freeform/capture_anim.sh
# Output: freeform/out/anim/<Light|Dark>/<Name>/{clip.mov,frames/frame_00001.png,...}
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
THEME="${THEME:-light}"
if [ "$THEME" = "dark" ]; then THEME_DIR="Dark"; else THEME_DIR="Light"; fi
OUT="$ROOT/out/anim/$THEME_DIR"
META="$ROOT/out/_meta_anim_$THEME"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/anim.log") 2>&1

echo "=== FREEFORM ANIM $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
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
esc2() { esc; esc; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
dbl() { "$TOOLS/uiclick" dblclick "$1" "$2" >/dev/null 2>&1; }
right() { "$TOOLS/uiclick" right "$1" "$2" >/dev/null 2>&1; }
drag() { "$TOOLS/uiclick" drag "$1" "$2" "$3" "$4" >/dev/null 2>&1; }

click_button() {
  local label="$1"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "$label" of sheet 1 of front window
  on error
    try
      click button "$label" of front window
    end try
  end try
end tell
APPLESCRIPT
  sleep 0.5
}
close_panel() {
  local label="$1"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button 1 of window "$label"
  on error
    try
      click button 1 of window 1
    end try
  end try
end tell
APPLESCRIPT
  sleep 0.5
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
card_geom() {
  # Onboarding cards are 480 pt wide, standalone layer-0 windows.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=400 && a[3]<=600 && a[4]>=450) {print $5; exit}}'
}
close_card() {
  local g x y w h
  g=$(card_geom)
  [ -z "$g" ] && { esc; sleep 0.4; return; }
  # AX Continue works when the card exposes its button; otherwise click the
  # two button positions used by the Welcome (centred) and What's New (right) cards.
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
  # Welcome and What's New can appear several seconds apart. Keep checking
  # for a card and only stop after a 3 s gap with none on screen.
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
  # On a fresh profile an "Enable iCloud Syncing?" prompt can appear after
  # onboarding. Click its AX "Not Now" button; if the sheet is not exposed,
  # find its 260x188 window and click the lower button. Do not use a fixed
  # coordinate: the prompt moves, and the upper button opens System Settings.
  local i g x y w h
  for i in 1 2 3; do
    osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Not Now" of front window
  on error
    try
      click button "Not Now" of sheet 1 of front window
    on error
      try
        click button 2 of sheet 1 of front window
      end try
    end try
  end try
end tell
APPLESCRIPT
    sleep 1.0
    g=$("$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=240 && a[3]<=300 && a[4]>=160 && a[4]<=220) {print $5; exit}}')
    if [ -n "$g" ]; then
      IFS=, read -r x y w h <<< "$g"
      click $((x + w / 2)) $((y + h - 25))
      sleep 1.0
    fi
  done
}
cleanup_objects() {
  esc2
  sleep 0.2
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.3
  click 250 620; sleep 0.3
  osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
  sleep 0.35
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.5
  click 250 620; sleep 0.25
  osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
  sleep 0.3
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.5
  esc2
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
  sleep 0.5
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
  sleep 0.5
}

rec() {
  local name="$1" dur="$2"; shift 2
  local dir="$OUT/$name"
  mkdir -p "$dir/frames"
  screencapture -V "$dur" "$dir/clip.mov" >/dev/null 2>&1 &
  local pid=$!
  sleep 0.9
  "$@" >/dev/null 2>&1
  wait $pid
  "$TOOLS/vidframes" "$dir/clip.mov" "$dir/frames" 24 >/dev/null 2>&1
  local n
  n=$(find "$dir/frames" -name '*.png' | wc -l | tr -d ' ')
  echo "ANIM $name frames=$n"
  sleep 0.4
}

# ---------------------------------------------------------------- prepare
echo "=== PREPARE ==="
open -a Freeform
sleep 5
# The Welcome card fills the screen and its Continue button sits near the
# bottom edge; SH-95 (the old guess) lands above the button and does nothing.
click $((SW/2)) $((SH-52)); sleep 2.5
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
# A delayed What's New card can still appear after the first dismissal; make
# sure the board is unobstructed before the first clip starts.
dismiss_onboarding
dismiss_icloud
# Rename only after the delayed prompts are gone: otherwise the iCloud sheet
# can swallow the title edit and leave the board named Untitled.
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
click 330 57; sleep 0.6
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
# What's New can still arrive tens of seconds after launch. Wait out its
# timer and re-check so the first clip starts on a clean board.
sleep 15
dismiss_onboarding
dismiss_icloud
# Retry the title in case a late onboarding card swallowed the first edit.
click 700 300; sleep 0.4
click 330 57; sleep 1.0
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
"$TOOLS/uiclick" move 850 560; sleep 1.0

# ---------------------------------------------------------------- actions
act_menu_file() {
  osascript <<'APPLESCRIPT'
tell application "System Events" to tell process "Freeform"
  click menu bar item "File" of menu bar 1
  delay 1.5
  key code 53
end tell
APPLESCRIPT
}
act_menu_shape() {
  osascript <<APPLESCRIPT
tell application "System Events" to tell process "Freeform"
  click menu bar item "Insert" of menu bar 1
  delay 0.5
  set p to position of menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
  set s to size of menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
  do shell script quoted form of "$TOOLS/uiclick" & " move " & ((item 1 of p) + 40) & " " & ((item 2 of p) + ((item 2 of s) / 2))
  delay 1.6
  key code 53
  delay 0.2
  key code 53
end tell
APPLESCRIPT
}
act_ctx_canvas() {
  right 850 560; sleep 1.6; esc
}
act_sticky() {
  menu_click Insert "Sticky Note"; sleep 1.6; esc
}
act_shape() {
  menu_sub Insert Shape "Rectangle"; sleep 1.5; esc
}
act_text() {
  menu_click Insert "Text Box"; sleep 0.8
  osascript -e 'tell application "System Events" to keystroke "Freeform"' >/dev/null 2>&1
  sleep 1.0
  esc
}
act_table() {
  menu_click Insert "Table"; sleep 1.6; esc
}
act_drawing() {
  menu_click Insert "Drawing"; sleep 1.0
  drag 430 300 650 470
  sleep 1.0
  esc
  sleep 0.5
  osascript -e 'tell application "System Events" to keystroke "z" using command down' >/dev/null 2>&1
  sleep 0.8
}
act_sidebar() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "View" of menu bar 1
  delay 0.3
  if exists menu item "Hide Sidebar" of menu 1 of menu bar item "View" of menu bar 1 then
    click menu item "Hide Sidebar" of menu 1 of menu bar item "View" of menu bar 1
  else
    click menu item "Show Sidebar" of menu 1 of menu bar item "View" of menu bar 1
  end if
end tell
APPLESCRIPT
  sleep 1.4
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
  sleep 1.0
}
act_zoom() {
  osascript -e 'tell application "System Events" to keystroke "+" using command down' >/dev/null 2>&1
  sleep 0.8
  osascript -e 'tell application "System Events" to keystroke "+" using command down' >/dev/null 2>&1
  sleep 1.0
  osascript -e 'tell application "System Events" to keystroke "0" using command down' >/dev/null 2>&1
}
library_open() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $4=="All Boards"' | grep -q .
}
open_board_from_library() {
  # The card title area opens the board reliably; the thumbnail does not.
  dbl 380 340; sleep 2.0
  if library_open; then
    osascript -e 'tell application "System Events" to keystroke "o" using command down' >/dev/null 2>&1
    sleep 1.6
  fi
  if library_open; then
    click 380 340; sleep 0.4
    osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
    sleep 1.6
  fi
  esc; sleep 0.5
}
act_library() {
  click 278 57; sleep 1.8
  open_board_from_library
}
act_library_views() {
  click 278 57; sleep 1.6
  click 651 57; sleep 1.2
  click 611 57; sleep 1.2
  open_board_from_library
}
act_tab() {
  menu_click View "Show Tab Bar"; sleep 0.8
  osascript -e 'tell application "System Events" to keystroke "t" using command down' >/dev/null 2>&1
  sleep 1.6
}
act_fullscreen() {
  osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' >/dev/null 2>&1
  sleep 2.0
  osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' >/dev/null 2>&1
  sleep 1.8
}
act_hub() {
  menu_click View "Show Content Hub"; sleep 2.6
  osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
  sleep 1.2
  esc
}
act_colors() {
  menu_click Format "Show Colors"; sleep 2.0
  close_panel "Colors"
}
act_scene() {
  click 700 300; sleep 0.4
  # The Empty Scene dialog can take a couple of seconds to appear.
  menu_sub View Scenes "Add Scene"; sleep 2.8
  click 512 422; sleep 1.4
  click 460 673; sleep 1.0
  click 460 673; sleep 0.4
}
act_move_resize() {
  menu_click Insert "Sticky Note"; sleep 1.2
  esc; sleep 0.3
  drag 620 380 400 300; sleep 1.2
  drag 499 400 570 470; sleep 1.2
  esc
}
act_share() {
  click 948 57; sleep 1.8
  esc; sleep 0.8
}
act_theme() {
  if [ "$THEME" = "dark" ]; then
    osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false' >/dev/null 2>&1
    sleep 1.6
    osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' >/dev/null 2>&1
  else
    osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' >/dev/null 2>&1
    sleep 1.6
    osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false' >/dev/null 2>&1
  fi
  sleep 1.4
}

# ---------------------------------------------------------------- record
rec Menu_File 4 act_menu_file
normalize_window

rec Menu_Insert_Shape_Submenu 4 act_menu_shape
normalize_window

rec Context_Canvas 4 act_ctx_canvas
normalize_window

rec Insert_Sticky_Note 4 act_sticky
cleanup_objects

rec Insert_Shape 4 act_shape
cleanup_objects

rec Insert_Text_Box 4 act_text
cleanup_objects

rec Insert_Table 4 act_table
cleanup_objects

rec Sidebar_Toggle 4 act_sidebar
normalize_window

rec Zoom_In_Out 4 act_zoom
osascript -e 'tell application "System Events" to keystroke "0" using command down' >/dev/null 2>&1
sleep 0.5

rec Library_Open_Close 9 act_library
normalize_window

rec Library_View_Switch 11 act_library_views
normalize_window

rec Tab_New 5 act_tab
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.2
menu_click View "Hide Tab Bar"; sleep 0.6
esc2

rec FullScreen_Toggle 6 act_fullscreen
normalize_window

rec ContentHub_Open_Close 6 act_hub
normalize_window

rec Colors_Panel 4 act_colors
normalize_window

rec Scene_Add 7 act_scene
esc2

rec Object_Move_Resize 7 act_move_resize
cleanup_objects

rec Share_Dialog 4 act_share
esc2

rec Theme_Switch 7 act_theme
normalize_window

# Drawing is last: Freeform keeps the drawing toolbar open after the clip.
rec Drawing_Stroke 4 act_drawing

defaults write com.apple.screencapture showCursor -bool false >/dev/null 2>&1 || true
echo "=== ANIM DONE $(date -u) ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files.txt"
find "$OUT" -name 'frame_*.png' | wc -l
