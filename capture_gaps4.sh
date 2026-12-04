#!/bin/bash
# Fourth pass: inline rename via the File menu (Return did not focus the row),
# and Quick Look Markup with a focus click before pressing the pen button.
#
# Usage: THEME=light ./capture/run.sh gaps4
set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/gaps4.log"
mkdir -p "$OUT/05_Dialogs" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== GAPS4 START $(date -u) theme=$THEME ==="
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

shot_window() {
  local path="$1" info id owner name geom x y w h
  info=$(front_window)
  if [ -z "$info" ]; then echo "NOID $path"; return 1; fi
  IFS=$'\t' read -r id owner name geom <<< "$info"
  IFS=',' read -r x y w h <<< "$geom"
  [ -z "${w:-}" ] && { echo "BADGEOM $path [$geom]"; return 1; }
  screencapture -x -R"$x,$y,$w,$h" "$OUT/$path" >>"$LOG" 2>&1 || { echo "RECTFAIL $path $geom"; return 1; }
  echo "WIN $path id=$id owner=$owner name=$name geom=$geom"
}

shot_state() { shot_full "$1"; sleep 0.4; shot_window "$2"; }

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

defaults write com.apple.dock autohide -bool true >>"$LOG" 2>&1
defaults write com.apple.dock show-recents -bool false >>"$LOG" 2>&1
killall Dock >>"$LOG" 2>&1
caffeinate -d -i -m -s >>"$LOG" 2>&1 &
sleep 1.2
mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'gaps4 demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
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

echo "=== RENAME VIA MENU ==="
select_item "Notes.txt"
sleep 0.6
open_top "File" "Rename"
sleep 1.2
shot_state "05_Dialogs/Rename_Inline.full.png" "05_Dialogs/Rename_Inline.png"
esc
sleep 0.6

echo "=== QUICK LOOK MARKUP ==="
select_item "Sample.png"
sleep 0.6
osascript -e 'tell application "System Events" to key code 49' >>"$LOG" 2>&1
sleep 2.0
INFO=$(front_window)
if [ -n "$INFO" ]; then
  IFS=$'\t' read -r _id _owner _name GEOM <<< "$INFO"
  IFS=',' read -r qx qy qw qh <<< "$GEOM"
  # Focus the Quick Look window first; the first click only activates it.
  "$ROOT/uiclick" click "$((qx+qw/2))" "$((qy+qh/2))" >>"$LOG" 2>&1
  sleep 0.7
  "$ROOT/uiclick" click "$((qx+qw-248))" "$((qy+20))" >>"$LOG" 2>&1
  sleep 1.2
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

find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files4.txt"
echo "=== GAPS4 DONE $(date -u) ==="
