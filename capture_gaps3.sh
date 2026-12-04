#!/bin/bash
# Third targeted pass: the five Finder-owned states whose first attempts were
# invalid.  No system dialogs here, so the run cannot block on a modal alert.
#
#   * Tags popover
#   * inline Rename
#   * Customize Toolbar sheet
#   * Quick Look Markup
#   * Finder Help window
#
# Usage: THEME=light ./capture/run.sh gaps3
set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/gaps3.log"
mkdir -p "$OUT/05_Dialogs" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== GAPS3 START $(date -u) theme=$THEME ==="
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
  "$ROOT/winlist" 2>>"$LOG" | awk -F'\t' -v sw="$SW" -v sh="$SH" '
    $2 >= 0 && $2 <= 10 && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {
      split($5, a, ",");
      if (a[3] >= 100 && a[4] >= 50 && a[3] <= sw && a[4] <= sh &&
          $3 != "Window Server" && $3 != "Dock" && $4 != "Menubar" && $4 != "Cursor") {
        print $1 "\t" $3 "\t" $4 "\t" $5; exit
      }
    }'
}

shot_rect() {
  local path="$1" geom="$2" x y w h
  IFS=',' read -r x y w h <<< "$geom"
  [ -z "${w:-}" ] && return 1
  screencapture -x -R"$x,$y,$w,$h" "$OUT/$path" >>"$LOG" 2>&1 || return 1
  echo "RECT $path $geom"
}

shot_window() {
  local path="$1" info id owner name geom
  info=$(front_window)
  if [ -z "$info" ]; then echo "NOID $path"; return 1; fi
  IFS=$'\t' read -r id owner name geom <<< "$info"
  shot_rect "$path" "$geom" || { echo "RECTFAIL $path $geom"; return 1; }
  echo "WIN $path id=$id owner=$owner name=$name geom=$geom"
}

shot_state() {
  shot_full "$1"
  sleep 0.4
  shot_window "$2"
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
    end try
  end tell
  return ""
end tell
APPLESCRIPT
)
  printf '%s' "$out"
}

ax_named_geom() {
  local proc="$1" pattern="$2" out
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

open_top() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    delay 0.3
    key code 53
    delay 0.2
    click menu bar item "$1" of menu bar 1
    delay 0.8
    click (first menu item of menu 1 of menu bar item "$1" of menu bar 1 whose name starts with "$2")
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
printf 'gaps3 demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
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

# --------------------------------------------------------------------- rename
echo "=== RENAME ==="
select_item "Notes.txt"
sleep 0.6
osascript -e 'tell application "System Events" to key code 36' >>"$LOG" 2>&1
sleep 1.0
shot_state "05_Dialogs/Rename_Inline.full.png" "05_Dialogs/Rename_Inline.png"
osascript -e 'tell application "System Events" to keystroke "a" using command down' >>"$LOG" 2>&1
osascript -e 'tell application "System Events" to keystroke "Notes renamed"' >>"$LOG" 2>&1
sleep 0.4
esc
sleep 0.5

# ----------------------------------------------------------------------- tags
echo "=== TAGS ==="
select_item "Notes.txt"
sleep 0.6
open_top "File" "Tags"
sleep 1.4
shot_state "05_Dialogs/Tags.full.png" "05_Dialogs/Tags.png"
esc
sleep 0.6

# ----------------------------------------------------------- customize toolbar
echo "=== CUSTOMIZE TOOLBAR ==="
esc
esc
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.7
open_top "View" "Customize Toolbar"
sleep 1.6
shot_full "05_Dialogs/Customize_Toolbar.full.png"
GEOM=$(ax_sheet_geom)
if [ -n "$GEOM" ]; then
  shot_rect "05_Dialogs/Customize_Toolbar.png" "$GEOM"
else
  echo "NOID 05_Dialogs/Customize_Toolbar.png"
fi
osascript <<'APPLESCRIPT' >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button "Done" of sheet 1 of window 1
    end try
  end tell
end tell
APPLESCRIPT
esc
sleep 0.7

# ------------------------------------------------------------------ quick look
echo "=== QUICK LOOK MARKUP ==="
select_item "Sample.png"
sleep 0.6
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 2.0
shot_full "05_Dialogs/Quick_Look_Markup.full.png"
INFO=$(front_window)
if [ -n "$INFO" ]; then
  IFS=$'\t' read -r _id _owner _name GEOM <<< "$INFO"
  IFS=',' read -r qx qy qw qh <<< "$GEOM"
  # The markup button is a pen icon 248 px from the right edge of the Quick
  # Look window, 20 px below its top edge.
  "$ROOT/uiclick" click "$((qx+qw-248))" "$((qy+20))" >>"$LOG" 2>&1
  sleep 2.0
  shot_full "05_Dialogs/Quick_Look_Markup.full.png"
  shot_window "05_Dialogs/Quick_Look_Markup.png"
else
  echo "NOID 05_Dialogs/Quick_Look_Markup.png"
fi
esc
esc
sleep 0.7

# ------------------------------------------------------------------------ help
echo "=== HELP ==="
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.5
open_top "Help" "Finder Help"
sleep 3.0
shot_full "05_Dialogs/Help_Window.full.png"
GEOM=$(ax_named_geom "HelpViewer" "")
[ -z "$GEOM" ] && GEOM=$(ax_named_geom "Finder" "Finder Help")
if [ -n "$GEOM" ]; then
  shot_rect "05_Dialogs/Help_Window.png" "$GEOM"
else
  echo "NOID 05_Dialogs/Help_Window.png"
fi
cmd_w
sleep 0.8

find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files3.txt"
echo "=== GAPS3 DONE $(date -u) ==="
