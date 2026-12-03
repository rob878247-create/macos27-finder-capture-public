#!/bin/bash
# Capture every Finder menu, submenu, context menu, settings pane and dialog on macOS 27.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/run.log"
mkdir -p "$OUT/01_MenuBar" "$OUT/02_Context" "$OUT/03_Settings" "$OUT/04_Windows" "$OUT/05_Dialogs" "$OUT/06_SystemMenus" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' >>"$LOG" 2>&1
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false' >>"$LOG" 2>&1
fi
sleep 1.5
system_profiler SPDisplaysDataType > "$META/display.txt" 2>&1

osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 1.5
DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}')
SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1920
[ -z "${SH:-}" ] && SH=1080
echo "SCREEN ${SW}x${SH}"

shot() { screencapture -x "$OUT/$1" >>"$LOG" 2>&1 || echo "SHOTFAIL $1"; }
shot_rect() {
  local path="$1" geom="$2" pad="${3:-12}"
  local x y w h
  IFS=',' read -r x y w h <<< "$geom"
  [ -z "${w:-}" ] && { echo "BADGEOM $path [$geom]"; return 1; }
  x=$((x)); y=$((y)); w=$((w)); h=$((h))
  local x1=$((x-pad)) y1=$((y-pad)) x2=$((x+w+pad)) y2=$((y+h+pad))
  [ $x1 -lt 0 ] && x1=0
  [ $y1 -lt 0 ] && y1=0
  [ $x2 -gt $SW ] && x2=$SW
  [ $y2 -gt $SH ] && y2=$SH
  screencapture -x -R"${x1},${y1},$((x2-x1)),$((y2-y1))" "$OUT/$path" >>"$LOG" 2>&1 || echo "RECTFAIL $path $geom"
}
front_geom() {
  osascript -e "tell application \"System Events\" to tell process \"$1\" to tell front window to return ((item 1 of position) as text) & \",\" & ((item 2 of position) as text) & \",\" & ((item 1 of size) as text) & \",\" & ((item 2 of size) as text)" 2>>"$LOG"
}
shot_front() {
  local path="$1" proc="${2:-Finder}" pad="${3:-16}" g
  g=$(front_geom "$proc")
  if [ -n "$g" ]; then shot_rect "$path" "$g" "$pad"; else echo "NOGEOM $path $proc"; return 1; fi
}
esc() { osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1; }
cmd_w() { osascript -e 'tell application "System Events" to keystroke "w" using command down' >>"$LOG" 2>&1; }

uiclick() { "$ROOT/uiclick" "$@" >>"$LOG" 2>&1; }
rclick() { esc; sleep 0.25; "$ROOT/uiclick" right "$1" "$2" >>"$LOG" 2>&1; }

click_tab() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    try
      click button "$1" of toolbar 1 of front window
    on error
      try
        click radio button "$1" of toolbar 1 of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
}

click_toolbar() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    delay 0.2
    try
      click button "$1" of toolbar 1 of front window
    on error
      try
        click menu button "$1" of toolbar 1 of front window
      on error
        try
          click (first button of toolbar 1 of front window whose description is "$1")
        on error
          try
            click (first menu button of toolbar 1 of front window whose description is "$1")
          end try
        end try
      end try
    end try
  end tell
end tell
APPLESCRIPT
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

dialog_shot() {
  sleep 1.3
  shot "05_Dialogs/$1.full.png"
  shot_front "05_Dialogs/$1.png" Finder 24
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

nav() {
  local name="$1" key="$2" mods="$3"
  osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
  sleep 0.5
  osascript -e "tell application \"System Events\" to keystroke \"$key\" using $mods" >>"$LOG" 2>&1
  sleep 1.4
  if ! shot_front "04_Windows/$name.png" Finder 14; then shot "04_Windows/$name.full.png"; fi
}

# ---------- preparation ----------
defaults write com.apple.dock autohide -bool true >>"$LOG" 2>&1
defaults write com.apple.dock show-recents -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
defaults -currentHost write com.apple.screensaver idleTime -int 0 >>"$LOG" 2>&1
caffeinate -d -i -m -s >>"$LOG" 2>&1 &
sleep 1.2
WP=$(ls /System/Library/Desktop\ Pictures/*.heic 2>/dev/null | head -1)
if [ -n "${WP:-}" ]; then
  osascript -e "tell application \"System Events\" to tell every desktop to set picture to \"$WP\"" >>"$LOG" 2>&1
fi
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 0.8
mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'menu capture demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
screencapture -x -R100,100,480,320 "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1
open "$HOME/FinderCaptureDemo"
sleep 1.6
WX=$((SW/10)); WY=$((SH/10)); WW=$((SW*3/5)); WH=$((SH*3/4))
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8
uiclick click $((WX+WW-300)) $((WY+WH-120))
sleep 0.3
echo "WINDOW ${WX},${WY} ${WW}x${WH}"
screencapture -x "$OUT/_meta/window_initial.png" >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to tell process "Finder" to tell front window to get {name, description} of every button of toolbar 1' > "$META/toolbar_buttons.txt" 2>&1

# ---------- 01 menu bar ----------
echo "=== MENU BAR ==="
for m in Apple Finder File Edit View Go Window Help; do
  esc; sleep 0.3
  osascript "$ROOT/menu_capture.applescript" "$m" "$OUT/01_MenuBar/$m" normal "$SW" "$SH" >>"$META/menus.txt" 2>&1
  echo "menu $m done"
done
for m in Apple Finder File Edit View Go Window; do
  esc; sleep 0.3
  osascript "$ROOT/menu_capture.applescript" "$m" "$OUT/01_MenuBar/${m}_Option" option "$SW" "$SH" >>"$META/menus.txt" 2>&1
  echo "menu $m (option) done"
done
esc

# ---------- 02 context menus ----------
echo "=== CONTEXT MENUS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.5
uiclick click $((WX+WW-300)) $((WY+WH-120))

ctx() {
  local name="$1" sub="${2:-}"
  sleep 0.7
  "$ROOT/uiclick" move 5 5 >>"$LOG" 2>&1
  sleep 0.3
  osascript "$ROOT/context_capture.applescript" "$OUT/02_Context/$name" "$sub" "$SW" "$SH" >>"$META/context.log" 2>&1
  sleep 0.3
}

# desktop
rclick $((SW-260)) $((SH-240))
ctx "Desktop"
rclick $((SW-260)) $((SH-240))
ctx "Desktop_Sort_By" "Sort By"
rclick $((SW-260)) $((SH-240))
ctx "Desktop_Use_Stacks" "Use Stacks"

# window empty area
rclick $((WX+WW-260)) $((WY+WH-140))
ctx "Window_Empty"
rclick $((WX+WW-260)) $((WY+WH-140))
ctx "Window_Group_By" "Group By"
rclick $((WX+WW-260)) $((WY+WH-140))
ctx "Window_Sort_By" "Sort By"

# rows: try accessibility first
ROW1=$(osascript "$ROOT/find_row.applescript" "Archive" log 2>>"$META/rows.log")
ROW2=$(osascript "$ROOT/find_row.applescript" "Projects" log 2>>"$META/rows.log")
ROW3=$(osascript "$ROOT/find_row.applescript" "Notes.txt" log 2>>"$META/rows.log")
echo "ROWS [$ROW1] [$ROW2] [$ROW3]"
row_center() {
  local g="$1" x y w h
  IFS=',' read -r x y w h <<< "$g"
  echo "$((x+w/2)) $((y+h/2))"
}
FBX=$((WX+320)); FB1=$((WY+90)); FB2=$((WY+114)); FB3=$((WY+138))
if [ -n "$ROW1" ]; then read -r R1X R1Y <<< "$(row_center "$ROW1")"; else R1X=$FBX; R1Y=$FB1; fi
if [ -n "$ROW3" ]; then read -r R3X R3Y <<< "$(row_center "$ROW3")"; else R3X=$FBX; R3Y=$FB3; fi
if [ -n "$ROW2" ]; then read -r R2X R2Y <<< "$(row_center "$ROW2")"; else R2X=$FBX; R2Y=$FB2; fi

rclick "$R1X" "$R1Y"
ctx "Folder"
rclick "$R1X" "$R1Y"
ctx "Folder_Share" "Share"
rclick "$R1X" "$R1Y"
ctx "Folder_Tags" "Tags"

rclick "$R3X" "$R3Y"
ctx "File"
rclick "$R3X" "$R3Y"
ctx "File_Open_With" "Open With"
rclick "$R3X" "$R3Y"
ctx "File_Share" "Share"
rclick "$R3X" "$R3Y"
ctx "File_Quick_Actions" "Quick Actions"
rclick "$R3X" "$R3Y"
ctx "File_Tags" "Tags"

uiclick click "$R1X" "$R1Y"
uiclick cmdclick "$R2X" "$R2Y"
rclick "$R2X" "$R2Y"
ctx "Multiple"
rclick "$R2X" "$R2Y"
ctx "Multiple_Open_With" "Open With"

# sidebar
rclick $((WX+95)) $((WY+320))
ctx "Sidebar"

# toolbar menus
click_toolbar "Action"; ctx "Toolbar_Action"
click_toolbar "Share"; ctx "Toolbar_Share"
click_toolbar "Group"; ctx "Toolbar_Group"
click_toolbar "Sort"; ctx "Toolbar_Sort"

# list header and title proxy
rclick $((WX+WW/2)) $((WY+66))
ctx "List_Header"
uiclick cmdclick $((WX+40)) $((WY+26))
ctx "Titlebar_Path"

# ---------- 03 Finder settings ----------
echo "=== SETTINGS ==="
esc
open_top "Finder" "Settings"
sleep 2.0
osascript -e 'tell application "System Events" to tell process "Finder" to get name of front window' > "$META/settings_window.txt" 2>&1
shot "03_Settings/Settings_General.full.png"
shot_front "03_Settings/Settings_General.png" Finder 20
for tab in Tags Sidebar Advanced; do
  click_tab "$tab"
  sleep 1.0
  shot "03_Settings/Settings_$tab.full.png"
  shot_front "03_Settings/Settings_$tab.png" Finder 20
done
cmd_w
sleep 0.8

# ---------- 04 View options, preview options, toolbar ----------
echo "=== VIEW OPTIONS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
for v in 1 2 3 4; do
  osascript -e "tell application \"System Events\" to keystroke \"$v\" using command down" >>"$LOG" 2>&1
  sleep 0.7
  osascript -e 'tell application "System Events" to keystroke "j" using command down' >>"$LOG" 2>&1
  sleep 1.2
  shot "05_Dialogs/View_Options_$v.full.png"
  shot_front "05_Dialogs/View_Options_$v.png" Finder 20
  osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button 1 of window "View Options"
    on error
      try
        click button 1 of sheet 1 of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
  sleep 0.5
done

osascript -e 'tell application "System Events" to keystroke "4" using command down' >>"$LOG" 2>&1
sleep 0.7
open_top "View" "Show Preview Options"
sleep 1.3
shot "05_Dialogs/Preview_Options.full.png"
shot_front "05_Dialogs/Preview_Options.png" Finder 20
osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button 1 of window "Preview Options"
    on error
      try
        click button 1 of sheet 1 of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
esc

osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.7
open_top "View" "Customize Toolbar"
sleep 1.5
shot "05_Dialogs/Customize_Toolbar.full.png"
shot_front "05_Dialogs/Customize_Toolbar.png" Finder 20
click_button "Done"
esc

# ---------- 05 Get Info ----------
echo "=== GET INFO ==="
select_item "Notes.txt"
sleep 0.6
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
dialog_shot "Get_Info_File"
cmd_w
sleep 0.6
select_item "Projects"
sleep 0.4
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
dialog_shot "Get_Info_Folder"
cmd_w
sleep 0.6
select_two
sleep 0.4
osascript -e 'tell application "System Events" to keystroke "i" using command down' >>"$LOG" 2>&1
dialog_shot "Get_Info_Multiple"
cmd_w
sleep 0.6

# ---------- 06 modal dialogs ----------
echo "=== DIALOGS ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}' >>"$LOG" 2>&1
dialog_shot "Go_to_Folder"
esc
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "k" using command down' >>"$LOG" 2>&1
dialog_shot "Connect_to_Server"
esc
sleep 0.5

select_item "Notes.txt"
sleep 0.4
open_top "File" "Tags"
dialog_shot "Tags"
esc
sleep 0.5

open_top "File" "New Smart Folder"
sleep 1.5
dialog_shot "New_Smart_Folder"
cmd_w
sleep 0.8

osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to keystroke "n" using {command down, shift down}' >>"$LOG" 2>&1
sleep 0.9
dialog_shot "New_Folder_Rename"
esc
sleep 0.4
osascript -e 'tell application "Finder" to delete (every item of folder "FinderCaptureDemo" of home whose name starts with "untitled folder")' >>"$LOG" 2>&1
select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to key code 36' >>"$LOG" 2>&1
sleep 0.7
dialog_shot "Rename_Inline"
esc
esc
sleep 0.4

# ---------- 07 Trash ----------
echo "=== TRASH ==="
printf 'trash me\n' > "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e 'tell application "Finder" to delete item "TrashMe.txt" of folder "FinderCaptureDemo" of home' >>"$LOG" 2>&1
sleep 1.0
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.5
shot "04_Windows/Trash.full.png"
shot_front "04_Windows/Trash.png" Finder 14
open_top "Finder" "Empty Trash"
dialog_shot "Empty_Trash"
click_button "Cancel"
esc
sleep 0.5

# ---------- 08 special folders ----------
echo "=== FOLDERS ==="
nav "Recents" "f" "{command down, shift down}"
nav "Applications" "a" "{command down, shift down}"
nav "Utilities" "u" "{command down, shift down}"
nav "Desktop" "d" "{command down, shift down}"
nav "Documents" "o" "{command down, shift down}"
nav "Downloads" "l" "{command down, option down}"
nav "Home" "h" "{command down, shift down}"
nav "Computer" "c" "{command down, shift down}"
nav "Network" "k" "{command down, shift down}"
nav "AirDrop" "r" "{command down, shift down}"
nav "iCloud_Drive" "i" "{command down, shift down}"

# ---------- 09 search ----------
echo "=== SEARCH ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to keystroke "f" using command down' >>"$LOG" 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "Notes"' >>"$LOG" 2>&1
sleep 1.2
shot "04_Windows/Search.full.png"
shot_front "04_Windows/Search.png" Finder 14
esc
esc
sleep 0.4

# ---------- 10 Quick Look ----------
echo "=== QUICK LOOK ==="
open "$HOME/FinderCaptureDemo"
sleep 1.2
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.5
select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 1.6
shot "05_Dialogs/Quick_Look_Text.full.png"
esc
sleep 0.8
select_item "Sample.png"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 1.8
shot "05_Dialogs/Quick_Look_Image.full.png"
for p in QuickLookUIService QuickLook; do
  osascript -e "tell application \"System Events\" to tell process \"$p\" to click button \"Markup\" of window 1" >>"$LOG" 2>&1 && break
done
sleep 1.5
shot "05_Dialogs/Quick_Look_Markup.full.png"
esc
esc
sleep 0.5

# ---------- 11 system menu extras ----------
echo "=== SYSTEM MENUS ==="
for p in ControlCenter SystemUIServer Spotlight Siri; do
  if pgrep -x "$p" >/dev/null 2>&1; then
    osascript "$ROOT/sysmenu_all.applescript" "$p" "$OUT/06_SystemMenus" "$SW" "$SH" >>"$META/sysmenus.txt" 2>&1
    echo "sysmenu $p done"
  else
    echo "sysmenu $p not running"
  fi
done

# ---------- 12 Help ----------
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
open_top "Help" "Finder Help"
sleep 2.0
shot "05_Dialogs/Help_Window.full.png"
cmd_w
sleep 0.8

# ---------- 13 Apple menu dialogs (last: may leave windows behind) ----------
echo "=== APPLE MENU ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
open_top "Apple" "About This Mac"
sleep 2.0
shot "05_Dialogs/About_This_Mac.full.png"
cmd_w
sleep 0.8
open_top "Apple" "Force Quit"
sleep 1.5
shot "05_Dialogs/Force_Quit.full.png"
esc
sleep 0.8
open_top "Apple" "Restart"
sleep 1.5
shot "05_Dialogs/Restart_Confirm.full.png"
esc
sleep 1.0
open_top "Apple" "Shut Down"
sleep 1.5
shot "05_Dialogs/Shut_Down_Confirm.full.png"
esc
sleep 1.0

# ---------- 14 Dock menus ----------
echo "=== DOCK ==="
defaults write com.apple.dock autohide -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
sleep 2.5
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8
for item in Finder Trash; do
  osascript "$ROOT/dock_menu.applescript" "$OUT/02_Context/Dock_$item" "$item" "$SW" "$SH" >>"$META/dock.log" 2>&1
  sleep 0.5
done

# ---------- 15 menus with no open windows ----------
echo "=== NO-WINDOW MENUS ==="
osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 1.2
for m in File Edit View Window Help; do
  esc; sleep 0.3
  osascript "$ROOT/menu_capture.applescript" "$m" "$OUT/01_MenuBar/NoWindow_$m" normal "$SW" "$SH" >>"$META/menus.txt" 2>&1
  echo "menu NoWindow $m done"
done

# ---------- inventory ----------
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files.txt"
du -sh "$OUT" >> "$META/files.txt"
echo "=== DONE $(date -u) ==="
