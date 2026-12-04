#!/bin/bash
# Second targeted pass for the dialog/panel states that capture_gaps.sh could
# not turn into a window crop.  It adds retries and an Accessibility fallback
# for sheets and panels that CGWindowList does not expose reliably.
#
# Usage: THEME=light ./capture/run.sh gaps2
set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/gaps2.log"
mkdir -p "$OUT/02_Context" "$OUT/05_Dialogs" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== GAPS2 START $(date -u) theme=$THEME ==="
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
echo "SCREEN ${SW}x${SH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1; }
cmd_w() { osascript -e 'tell application "System Events" to keystroke "w" using command down' >>"$LOG" 2>&1; }
shot_full() { screencapture -x "$OUT/$1" >>"$LOG" 2>&1 || echo "SHOTFAIL $1"; }

front_window() {
  local layer_max="${1:-10}" attempt out
  for attempt in 1 2 3 4; do
    out=$("$ROOT/winlist" 2>>"$LOG" | awk -F'\t' -v sw="$SW" -v sh="$SH" -v lm="$layer_max" '
      $2 >= 0 && $2 <= lm && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {
        split($5, a, ",");
        if (a[3] >= 100 && a[4] >= 50 && a[3] <= sw && a[4] <= sh &&
            $3 != "Window Server" && $3 != "Dock" && $4 != "Menubar" && $4 != "Cursor") {
          print $1 "\t" $3 "\t" $4 "\t" $5; exit
        }
      }')
    [ -n "$out" ] && { printf '%s\n' "$out"; return 0; }
    sleep 0.4
  done
  return 1
}

shot_rect() {
  local path="$1" geom="$2" x y w h
  IFS=',' read -r x y w h <<< "$geom"
  [ -z "${w:-}" ] && return 1
  screencapture -x -R"$x,$y,$w,$h" "$OUT/$path" >>"$LOG" 2>&1 || return 1
  echo "AXWIN $path geom=$geom"
}

shot_window() {
  local path="$1" layer_max="${2:-10}" info id owner name geom
  info=$(front_window "$layer_max") || { echo "NOID $path"; return 1; }
  IFS=$'\t' read -r id owner name geom <<< "$info"
  shot_rect "$path" "$geom" || { echo "RECTFAIL $path $geom"; return 1; }
  echo "WIN $path id=$id owner=$owner name=$name geom=$geom"
}

shot_state() {
  local full="$1" window="$2" layer_max="${3:-10}"
  shot_full "$full"
  sleep 0.5
  shot_window "$window" "$layer_max"
}

# AX geometry helpers -------------------------------------------------------
ax_named_geom() {
  local proc="$1" pattern="${2:-}" out
  out=$(osascript <<APPLESCRIPT 2>>"$LOG"
tell application "System Events"
  try
    tell process "$proc"
      repeat with w in windows
        try
          set n to name of w
          if "$pattern" is "" or n contains "$pattern" then
            set p to position of w
            set s to size of w
            return (item 1 of p) & "," & (item 2 of p) & "," & (item 1 of s) & "," & (item 2 of s)
          end if
        end try
      end repeat
    end tell
  end try
  return ""
end tell
APPLESCRIPT
)
  printf '%s' "$out"
}

ax_sheet_geom() {
  local out
  out=$(osascript <<'APPLESCRIPT' 2>>"$LOG"
tell application "System Events"
  tell process "Finder"
    try
      tell window 1
        set p to position of sheet 1
        set s to size of sheet 1
        return (item 1 of p) & "," & (item 2 of p) & "," & (item 1 of s) & "," & (item 2 of s)
      end tell
    on error
      try
        set p to position of window 1
        set s to size of window 1
        return (item 1 of p) & "," & (item 2 of p) & "," & (item 1 of s) & "," & (item 2 of s)
      end try
    end try
  end tell
end tell
APPLESCRIPT
)
  printf '%s' "$out"
}

shot_ax_named() {
  local path="$1" proc="$2" pattern="${3:-}" geom
  geom=$(ax_named_geom "$proc" "$pattern")
  [ -n "$geom" ] && shot_rect "$path" "$geom"
}

shot_ax_sheet() {
  local path="$1" geom
  geom=$(ax_sheet_geom)
  [ -n "$geom" ] && shot_rect "$path" "$geom"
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

select_item() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "Finder"
  activate
  set targetFolder to folder "FinderCaptureDemo" of home
  set selection to {item "$1" of targetFolder}
end tell
APPLESCRIPT
}

# ---------------------------------------------------------------- preparation
defaults write com.apple.dock autohide -bool true >>"$LOG" 2>&1
defaults write com.apple.dock show-recents -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
caffeinate -d -i -m -s >>"$LOG" 2>&1 &
sleep 1.2
mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'gaps2 demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
ICON=/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns
[ -f "$ICON" ] && sips -s format png -z 512 512 "$ICON" --out "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 0.8
open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
sleep 1.8
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8

# ------------------------------------------------------------------ dialogs
echo "=== GO TO FOLDER ==="
osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}' >>"$LOG" 2>&1
sleep 1.4
shot_state "05_Dialogs/Go_to_Folder.full.png" "05_Dialogs/Go_to_Folder.png" || shot_ax_sheet "05_Dialogs/Go_to_Folder.png"
esc; sleep 0.6

echo "=== ABOUT THIS MAC ==="
open_top "Apple" "About This Mac"
sleep 2.2
shot_state "05_Dialogs/About_This_Mac.full.png" "05_Dialogs/About_This_Mac.png" || shot_ax_named "05_Dialogs/About_This_Mac.png" "System Information" "About" || shot_ax_named "05_Dialogs/About_This_Mac.png" "Finder" "About"
cmd_w; sleep 0.9

echo "=== FORCE QUIT ==="
open_top "Apple" "Force Quit"
sleep 1.6
shot_state "05_Dialogs/Force_Quit.full.png" "05_Dialogs/Force_Quit.png" 101 || shot_ax_named "05_Dialogs/Force_Quit.png" "loginwindow" "" || shot_ax_named "05_Dialogs/Force_Quit.png" "Finder" "Force"
esc; sleep 0.9

echo "=== RESTART ==="
open_top "Apple" "Restart"
sleep 1.6
shot_state "05_Dialogs/Restart_Confirm.full.png" "05_Dialogs/Restart_Confirm.png" 101 || shot_ax_named "05_Dialogs/Restart_Confirm.png" "loginwindow" ""
esc; sleep 1.0

echo "=== SHUT DOWN ==="
open_top "Apple" "Shut Down"
sleep 1.6
shot_state "05_Dialogs/Shut_Down_Confirm.full.png" "05_Dialogs/Shut_Down_Confirm.png" 101 || shot_ax_named "05_Dialogs/Shut_Down_Confirm.png" "loginwindow" ""
esc; sleep 1.0

echo "=== EMPTY TRASH ==="
printf 'trash me\n' > "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e 'tell application "Finder" to delete item "TrashMe.txt" of folder "FinderCaptureDemo" of home' >>"$LOG" 2>&1
sleep 0.9
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.4
open_top "Finder" "Empty Trash"
sleep 1.6
shot_state "05_Dialogs/Empty_Trash.full.png" "05_Dialogs/Empty_Trash.png" || shot_ax_sheet "05_Dialogs/Empty_Trash.png"
esc; sleep 0.8

echo "=== HELP ==="
open_top "Help" "Finder Help"
sleep 2.6
shot_state "05_Dialogs/Help_Window.full.png" "05_Dialogs/Help_Window.png" 101 || shot_ax_named "05_Dialogs/Help_Window.png" "HelpViewer" "" || shot_ax_named "05_Dialogs/Help_Window.png" "Finder" "Help"
cmd_w; sleep 0.9

echo "=== QUICK LOOK TEXT ==="
select_item "Notes.txt"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 1.9
shot_state "05_Dialogs/Quick_Look_Text.full.png" "05_Dialogs/Quick_Look_Text.png" || shot_ax_named "05_Dialogs/Quick_Look_Text.png" "Finder" "Quick Look" || shot_ax_named "05_Dialogs/Quick_Look_Text.png" "QuickLookUIService" ""
esc; sleep 0.9

echo "=== QUICK LOOK IMAGE ==="
select_item "Sample.png"
sleep 0.5
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 2.0
shot_state "05_Dialogs/Quick_Look_Image.full.png" "05_Dialogs/Quick_Look_Image.png" || shot_ax_named "05_Dialogs/Quick_Look_Image.png" "Finder" "Quick Look" || shot_ax_named "05_Dialogs/Quick_Look_Image.png" "QuickLookUIService" ""

echo "=== QUICK LOOK MARKUP ==="
osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button "Markup" of window "Quick Look"
    on error
      try
        click button "Markup" of window 1
      end try
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.8
shot_state "05_Dialogs/Quick_Look_Markup.full.png" "05_Dialogs/Quick_Look_Markup.png" || shot_ax_named "05_Dialogs/Quick_Look_Markup.png" "Finder" "Quick Look"
esc; esc; sleep 0.8

echo "=== TAGS ==="
select_item "Notes.txt"
sleep 0.5
open_top "File" "Tags"
sleep 1.6
shot_state "05_Dialogs/Tags.full.png" "05_Dialogs/Tags.png" || shot_ax_named "05_Dialogs/Tags.png" "Finder" "Tags"
esc; sleep 0.8

echo "=== RENAME INLINE ==="
select_item "Notes.txt"
sleep 0.5
open_top "File" "Rename"
sleep 1.2
shot_state "05_Dialogs/Rename_Inline.full.png" "05_Dialogs/Rename_Inline.png"
esc; esc; sleep 0.5

echo "=== CUSTOMIZE TOOLBAR ==="
esc; esc; sleep 0.5
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.8
open_top "View" "Customize Toolbar"
sleep 1.7
shot_state "05_Dialogs/Customize_Toolbar.full.png" "05_Dialogs/Customize_Toolbar.png" || shot_ax_named "05_Dialogs/Customize_Toolbar.png" "Finder" "Customize"
osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button "Done" of sheet 1 of window 1
    end try
  end tell
end tell
APPLESCRIPT
esc; sleep 0.6

find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files2.txt"
echo "=== GAPS2 DONE $(date -u) ==="
