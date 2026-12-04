#!/bin/bash
# Fill the gaps left by the first static pass:
#   * static Icon / List / Column / Gallery window states;
#   * per-window crops for Finder Settings;
#   * per-window crops for every dialog, panel and popover;
#   * full-screen Trash item context menu;
#   * re-shots of dialog states whose first capture missed the dialog.
#
# The original capture_all.sh used AX `front window` geometry.  For sheets that
# returns the parent window, and for panels owned by another process it returns
# nothing.  This pass asks CGWindowList for the frontmost real window and
# captures its exact rectangle, which works for sheets, panels and popovers.
#
# Usage: THEME=light ./capture/run.sh gaps
set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/gaps.log"
mkdir -p "$OUT/02_Context" "$OUT/03_Settings" "$OUT/04_Windows" "$OUT/05_Dialogs" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== GAPS START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' >>"$LOG" 2>&1
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false' >>"$LOG" 2>&1
fi
sleep 1.5

DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}')
SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
WX=$((SW/10)); WY=$((SH/10)); WW=$((SW*3/5)); WH=$((SH*3/4))
echo "SCREEN ${SW}x${SH} WINDOW ${WX},${WY} ${WW}x${WH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1; }
cmd_w() { osascript -e 'tell application "System Events" to keystroke "w" using command down' >>"$LOG" 2>&1; }
shot_full() { screencapture -x "$OUT/$1" >>"$LOG" 2>&1 || echo "SHOTFAIL $1"; }

# Frontmost real window: layer 0..10, sane size, not the menu bar or Dock.
# CGWindowList is ordered front-to-back, so the first match is the dialog /
# sheet / popover / main window that the user would see.
front_window() {
  "$ROOT/winlist" 2>>"$LOG" | awk -F'\t' -v sw="$SW" -v sh="$SH" '
    $2 >= 0 && $2 <= 10 && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {
      split($5, a, ",");
      if (a[3] >= 120 && a[4] >= 60 && a[3] <= sw && a[4] <= sh &&
          $3 != "Window Server" && $3 != "Dock") {
        print $1 "\t" $3 "\t" $4 "\t" $5; exit
      }
    }'
}

# Capture the frontmost window by its CGWindowList rectangle.  Region capture
# is used instead of `screencapture -l` because it needs no extra TCC grant and
# produces exactly the window frame (no desktop around it).
shot_window() {
  local path="$1" info id owner name geom x y w h
  info=$(front_window)
  if [ -z "$info" ]; then
    echo "NOID $path"
    return 1
  fi
  IFS=$'\t' read -r id owner name geom <<< "$info"
  IFS=',' read -r x y w h <<< "$geom"
  [ -z "${w:-}" ] && { echo "BADGEOM $path [$geom]"; return 1; }
  screencapture -x -R"$x,$y,$w,$h" "$OUT/$path" >>"$LOG" 2>&1 || {
    echo "RECTFAIL $path id=$id geom=$geom"
    return 1
  }
  local pw ph
  pw=$(sips -g pixelWidth "$OUT/$path" 2>/dev/null | awk '/pixelWidth/{print $2}')
  ph=$(sips -g pixelHeight "$OUT/$path" 2>/dev/null | awk '/pixelHeight/{print $2}')
  echo "WIN $path id=$id owner=$owner name=$name geom=$geom ${pw}x${ph}"
}

shot_state() {
  local full="$1" window="$2"
  shot_full "$full"
  sleep 0.25
  shot_window "$window"
}

open_top() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    delay 0.3
    key code 53
    delay 0.2
    try
      click menu bar item "$1" of menu bar 1
    on error
      if "$1" is "Apple" then click menu bar item 1 of menu bar 1
    end try
    delay 0.7
    try
      click (first menu item of menu 1 of menu bar item "$1" of menu bar 1 whose name starts with "$2")
    on error
      if "$1" is "Apple" then click (first menu item of menu 1 of menu bar item 1 of menu bar 1 whose name starts with "$2")
    end try
  end tell
end tell
APPLESCRIPT
}

click_tab() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    try
      click radio button "$1" of toolbar 1 of front window
    on error
      try
        click button "$1" of toolbar 1 of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
}

click_button() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click (first button of front window whose name is "$1")
    on error
      try
        click (first button of sheet 1 of front window whose name is "$1")
      end try
    end try
  end tell
end tell
APPLESCRIPT
}

select_item() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "Finder"
  activate
  set targetFolder to folder "FinderCaptureDemo" of home
  set selection to {item "$1" of targetFolder}
end tell
APPLESCRIPT
}

select_two() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "Finder"
  activate
  set targetFolder to folder "FinderCaptureDemo" of home
  set selection to {item "Archive" of targetFolder, item "Projects" of targetFolder}
end tell
APPLESCRIPT
}

# ---------------------------------------------------------------- preparation
defaults write com.apple.dock autohide -bool true >>"$LOG" 2>&1
defaults write com.apple.dock show-recents -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
defaults -currentHost write com.apple.screensaver idleTime -int 0 >>"$LOG" 2>&1
caffeinate -d -i -m -s >>"$LOG" 2>&1 &
sleep 1.2

mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'menu capture demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"

# A real, visible image for Quick Look.  The first run captured a black region;
# use a system icon at 512x512 so the preview has recognisable content.
ICON=/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns
if [ -f "$ICON" ]; then
  sips -s format png -z 512 512 "$ICON" --out "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1
fi
if [ ! -s "$HOME/FinderCaptureDemo/Sample.png" ]; then
  screencapture -x -R200,200,400,300 "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1
fi

osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 0.8
open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
sleep 1.8
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8

# ------------------------------------------------------------- view modes
echo "=== VIEW MODES ==="
for spec in "1 Icon" "2 List" "3 Column" "4 Gallery"; do
  set -- $spec
  key="$1"; name="$2"
  osascript -e "tell application \"System Events\" to keystroke \"$key\" using command down" >>"$LOG" 2>&1
  sleep 1.1
  shot_state "04_Windows/View_$name.full.png" "04_Windows/View_$name.png"
  echo "view $name done"
done
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.7

# --------------------------------------------------------------- settings
echo "=== SETTINGS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to keystroke "," using command down' >>"$LOG" 2>&1
sleep 2.0
for tab in General Tags Sidebar Advanced; do
  click_tab "$tab"
  sleep 1.0
  shot_state "03_Settings/Settings_$tab.full.png" "03_Settings/Settings_$tab.png"
  echo "settings $tab done"
done
cmd_w
sleep 0.8

# ---------------------------------------------------------------- dialogs
echo "=== DIALOGS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.4

select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
sleep 1.3
shot_state "05_Dialogs/Get_Info_File.full.png" "05_Dialogs/Get_Info_File.png"
cmd_w
sleep 0.7

select_item "Projects"
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
sleep 1.3
shot_state "05_Dialogs/Get_Info_Folder.full.png" "05_Dialogs/Get_Info_Folder.png"
cmd_w
sleep 0.7

select_two
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
sleep 1.3
shot_state "05_Dialogs/Get_Info_Multiple.full.png" "05_Dialogs/Get_Info_Multiple.png"
cmd_w
sleep 0.7

osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}' >>"$LOG" 2>&1
sleep 1.2
shot_state "05_Dialogs/Go_to_Folder.full.png" "05_Dialogs/Go_to_Folder.png"
esc
sleep 0.5

osascript -e 'tell application "System Events" to keystroke "k" using command down' >>"$LOG" 2>&1
sleep 1.2
shot_state "05_Dialogs/Connect_to_Server.full.png" "05_Dialogs/Connect_to_Server.png"
esc
sleep 0.5

select_item "Notes.txt"
sleep 0.4
open_top "File" "Tags"
sleep 1.2
shot_state "05_Dialogs/Tags.full.png" "05_Dialogs/Tags.png"
esc
sleep 0.5

open_top "File" "New Smart Folder"
sleep 1.5
shot_state "05_Dialogs/New_Smart_Folder.full.png" "05_Dialogs/New_Smart_Folder.png"
cmd_w
sleep 0.8

osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to keystroke "n" using {command down, shift down}' >>"$LOG" 2>&1
sleep 0.9
shot_state "05_Dialogs/New_Folder_Rename.full.png" "05_Dialogs/New_Folder_Rename.png"
esc
sleep 0.4
osascript -e 'tell application "Finder" to delete (every item of folder "FinderCaptureDemo" of home whose name starts with "untitled folder")' >>"$LOG" 2>&1

select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to key code 36' >>"$LOG" 2>&1
sleep 0.9
shot_state "05_Dialogs/Rename_Inline.full.png" "05_Dialogs/Rename_Inline.png"
esc
esc
sleep 0.4

# View Options, one per view mode.  Use the menu item instead of Cmd-J so the
# popover is guaranteed to be opened for List and Gallery too.
for v in 1 2 3 4; do
  osascript -e "tell application \"System Events\" to keystroke \"$v\" using command down" >>"$LOG" 2>&1
  sleep 0.7
  open_top "View" "Show View Options"
  sleep 1.3
  shot_state "05_Dialogs/View_Options_$v.full.png" "05_Dialogs/View_Options_$v.png"
  esc
  sleep 0.5
done

osascript -e 'tell application "System Events" to keystroke "4" using command down' >>"$LOG" 2>&1
sleep 0.7
open_top "View" "Show Preview Options"
sleep 1.3
shot_state "05_Dialogs/Preview_Options.full.png" "05_Dialogs/Preview_Options.png"
esc
sleep 0.5

osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.7
open_top "View" "Customize Toolbar"
sleep 1.5
shot_state "05_Dialogs/Customize_Toolbar.full.png" "05_Dialogs/Customize_Toolbar.png"
click_button "Done"
esc
sleep 0.5

select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 1.6
shot_state "05_Dialogs/Quick_Look_Text.full.png" "05_Dialogs/Quick_Look_Text.png"
esc
sleep 0.8

select_item "Sample.png"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 1.8
shot_state "05_Dialogs/Quick_Look_Image.full.png" "05_Dialogs/Quick_Look_Image.png"
for p in QuickLookUIService QuickLook; do
  osascript -e "tell application \"System Events\" to tell process \"$p\" to click button \"Markup\" of window 1" >>"$LOG" 2>&1 && break
done
sleep 1.8
shot_state "05_Dialogs/Quick_Look_Markup.full.png" "05_Dialogs/Quick_Look_Markup.png"
esc
esc
sleep 0.5

# ---------------------------------------------------------------- trash
echo "=== TRASH ==="
printf 'trash me\n' > "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e 'tell application "Finder" to delete item "TrashMe.txt" of folder "FinderCaptureDemo" of home' >>"$LOG" 2>&1
sleep 1.0
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.5
osascript -e 'tell application "Finder" to set bounds of window "Trash" to {200, 150, 700, 500}' >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8
FOUND=0
for y in 262 270 278 286 294 302 310; do
  for x in 380 440 500 560; do
    esc; sleep 0.3
    "$ROOT/uiclick" right "$x" "$y" >>"$LOG" 2>&1
    sleep 0.8
    RECT=$("$ROOT/winlist" --menus 2>/dev/null)
    if [ -n "$RECT" ]; then
      IFS=',' read -r rx ry rw rh <<< "$RECT"
      if [ "$rw" -ge 200 ] && [ "$rh" -ge 200 ]; then
        shot_full "02_Context/Trash_Item_full.png"
        echo "TRASH ITEM $x,$y rect=$RECT"
        FOUND=1
        break 2
      fi
    fi
  done
done
[ "$FOUND" = "0" ] && echo "TRASH ITEM FAIL"
esc
sleep 0.4
osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1

# ---------------------------------------------------------------- Apple menus
echo "=== APPLE DIALOGS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
open_top "Apple" "About This Mac"
sleep 2.0
shot_state "05_Dialogs/About_This_Mac.full.png" "05_Dialogs/About_This_Mac.png"
cmd_w
sleep 0.8

open_top "Apple" "Force Quit"
sleep 1.5
shot_state "05_Dialogs/Force_Quit.full.png" "05_Dialogs/Force_Quit.png"
esc
sleep 0.8

open_top "Apple" "Restart"
sleep 1.5
shot_state "05_Dialogs/Restart_Confirm.full.png" "05_Dialogs/Restart_Confirm.png"
esc
sleep 1.0

open_top "Apple" "Shut Down"
sleep 1.5
shot_state "05_Dialogs/Shut_Down_Confirm.full.png" "05_Dialogs/Shut_Down_Confirm.png"
esc
sleep 1.0

# ---------------------------------------------------------------- Empty Trash
echo "=== EMPTY TRASH ==="
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.2
open_top "Finder" "Empty Trash"
sleep 1.5
shot_state "05_Dialogs/Empty_Trash.full.png" "05_Dialogs/Empty_Trash.png"
click_button "Cancel"
esc
sleep 0.6

# ---------------------------------------------------------------- Help
echo "=== HELP ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
open_top "Help" "Finder Help"
sleep 2.0
shot_state "05_Dialogs/Help_Window.full.png" "05_Dialogs/Help_Window.png"
cmd_w
sleep 0.8

# ---------------------------------------------------------------- inventory
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files.txt"
echo "=== GAPS DONE $(date -u) ==="
