#!/bin/bash
# Record short screen videos of Finder/macOS UI animations, then extract every frame.
# Theme: THEME=light|dark. Output: out/<theme>/Animations/<name>/{clip.mov,frames/*.png}
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME/Animations"
META="$ROOT/out/$THEME/_meta"
LOG="$META/anim.log"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== ANIM START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' >>"$LOG" 2>&1
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false' >>"$LOG" 2>&1
fi
sleep 1.5

defaults write com.apple.dock autohide -bool true >>"$LOG" 2>&1
defaults write com.apple.dock show-recents -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
sleep 1.5
caffeinate -d -i -m -s >>"$LOG" 2>&1 &

mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'menu capture demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
screencapture -x -R100,100,480,320 "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1

DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}')
SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
WX=$((SW/10)); WY=$((SH/10)); WW=$((SW*3/5)); WH=$((SH*3/4))
echo "SCREEN ${SW}x${SH} WINDOW ${WX},${WY} ${WW}x${WH}"

osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 0.8
open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
sleep 1.8
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8

ensure_window() {
  local n
  n=$(osascript -e 'tell application "Finder" to count windows' 2>/dev/null)
  if [ "${n:-0}" = "0" ]; then
    open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
    sleep 1.6
  fi
  osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
  osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
  sleep 0.6
}

select_notes() {
  osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "Finder"
  activate
  set selection to {item "Notes.txt" of folder "FinderCaptureDemo" of home}
end tell
APPLESCRIPT
  sleep 0.4
}

rec() {
  local name="$1"; shift
  local dir="$OUT/$name"
  mkdir -p "$dir/frames"
  screencapture -V 3 "$dir/clip.mov" >>"$LOG" 2>&1 &
  local pid=$!
  sleep 0.9
  "$@" >>"$LOG" 2>&1
  wait $pid
  "$ROOT/vidframes" "$dir/clip.mov" "$dir/frames" 24 >>"$LOG" 2>&1
  echo "anim $name frames=$(ls "$dir/frames" 2>/dev/null | wc -l | tr -d ' ')"
  sleep 0.5
}

# ---------- actions ----------
act_menu_file() {
  osascript <<'APPLESCRIPT'
tell application "System Events"
  tell process "Finder"
    click menu bar item "File" of menu bar 1
    delay 1.5
    key code 53
  end tell
end tell
APPLESCRIPT
}

act_menu_sort_submenu() {
  osascript <<APPLESCRIPT
tell application "System Events"
  tell process "Finder"
    click menu bar item "View" of menu bar 1
    delay 0.5
    set p to position of menu item "Sort By" of menu 1 of menu bar item "View" of menu bar 1
    set s to size of menu item "Sort By" of menu 1 of menu bar item "View" of menu bar 1
    set mx to (item 1 of p) + 40
    set my to (item 2 of p) + ((item 2 of s) / 2)
    do shell script quoted form of "$ROOT/uiclick" & " move " & mx & " " & my
    delay 1.3
    key code 53
    delay 0.2
    key code 53
  end tell
end tell
APPLESCRIPT
}

act_ctx_window() {
  "$ROOT/uiclick" right $((WX+WW-200)) $((WY+WH-160))
  sleep 1.4
  osascript -e 'tell application "System Events" to key code 53'
  sleep 0.3
}

act_ctx_desktop() {
  "$ROOT/uiclick" right $((SW-140)) $((SH-420))
  sleep 1.4
  osascript -e 'tell application "System Events" to key code 53'
  sleep 0.3
}

act_quicklook() {
  select_notes
  osascript -e 'tell application "System Events" to key code 49'
  sleep 1.6
  osascript -e 'tell application "System Events" to key code 49'
  sleep 0.3
}

act_view_switch() {
  osascript -e 'tell application "System Events" to keystroke "1" using command down'
  sleep 0.7
  osascript -e 'tell application "System Events" to keystroke "2" using command down'
  sleep 0.7
  osascript -e 'tell application "System Events" to keystroke "3" using command down'
  sleep 0.7
  osascript -e 'tell application "System Events" to keystroke "4" using command down'
  sleep 0.7
}

act_minimize() {
  osascript -e 'tell application "System Events" to tell process "Finder" to click button 2 of front window'
  sleep 1.7
}

act_fullscreen() {
  osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}'
  sleep 1.8
}

act_mission() {
  osascript -e 'tell application "System Events" to key code 126 using control down'
  sleep 1.5
  osascript -e 'tell application "System Events" to key code 53'
}

act_appexpose() {
  osascript -e 'tell application "System Events" to key code 125 using control down'
  sleep 1.5
  osascript -e 'tell application "System Events" to key code 53'
}

act_dock_reveal() {
  "$ROOT/uiclick" move $((SW/2)) $((SH-2))
  sleep 1.2
  "$ROOT/uiclick" move $((SW/2)) $((SH/2))
  sleep 0.5
}

act_tile_left() {
  osascript <<'APPLESCRIPT'
tell application "System Events"
  tell process "Finder"
    click menu bar item "Window" of menu bar 1
    delay 0.4
    click menu item "Move & Resize" of menu 1 of menu bar item "Window" of menu bar 1
    delay 0.4
    click menu item 1 of menu 1 of menu item "Move & Resize" of menu 1 of menu bar item "Window" of menu bar 1
  end tell
end tell
APPLESCRIPT
  sleep 1.2
}

act_settings() {
  osascript -e 'tell application "System Events" to keystroke "," using command down'
  sleep 2
  osascript <<'APPLESCRIPT'
tell application "System Events"
  tell process "Finder"
    try
      click button 1 of window "Finder Settings"
    on error
      try
        click button 1 of window 1
      end try
    end try
  end tell
end tell
APPLESCRIPT
  sleep 0.6
}

act_window_zoom() {
  osascript -e 'tell application "System Events" to tell process "Finder" to click button 3 of front window'
  sleep 1.3
}

# ---------- record ----------
ensure_window
rec Menu_File act_menu_file

ensure_window
rec Menu_View_Sort_By act_menu_sort_submenu

ensure_window
rec Context_Menu_Window act_ctx_window

ensure_window
rec Context_Menu_Desktop act_ctx_desktop

ensure_window
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8
rec QuickLook_Open_Close act_quicklook

ensure_window
osascript -e 'tell application "System Events" to keystroke "4" using command down' >>"$LOG" 2>&1
sleep 0.6
rec View_Switch_Gallery_List_Column act_view_switch

ensure_window
rec Window_Minimize act_minimize

ensure_window
rec Window_FullScreen act_fullscreen
osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1
sleep 0.6
osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' >>"$LOG" 2>&1
sleep 1.6

ensure_window
rec Mission_Control act_mission

ensure_window
rec App_Expose act_appexpose

ensure_window
rec Dock_Reveal act_dock_reveal

ensure_window
rec Window_Tile_Left act_tile_left

ensure_window
rec Finder_Settings_Open act_settings

ensure_window
rec Window_Zoom act_window_zoom

osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
echo "=== ANIM DONE $(date -u) ==="
ls -1 "$OUT" | sed 's/^/anim: /'
