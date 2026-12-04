#!/bin/bash
# Diagnostic probe: dump CGWindowList and AX window geometry for the dialogs
# whose window crops were not found by capture_gaps.sh.  Not part of the
# collection; used to tune the capture scripts.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/out/${THEME:-light}"
META="$OUT/_meta"
LOG="$META/window_probe.log"
mkdir -p "$OUT/05_Dialogs" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== WINDOW PROBE $(date -u) ==="
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
sleep 1
mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'probe\n' > "$HOME/FinderCaptureDemo/Notes.txt"
ICON=/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns
[ -f "$ICON" ] && sips -s format png -z 512 512 "$ICON" --out "$HOME/FinderCaptureDemo/Sample.png" >/dev/null 2>&1
osascript -e 'tell application "Finder" to close every window'
sleep 0.6
open "$HOME/FinderCaptureDemo"
sleep 1.6
osascript -e 'tell application "Finder" to set bounds of front window to {102, 76, 716, 652}'
osascript -e 'tell application "Finder" to activate'
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "2" using command down'
sleep 0.8

dump() {
  local label="$1"
  echo "=== WINLIST $label ==="
  "$ROOT/winlist"
  echo "=== AX $label ==="
  osascript <<'APPLESCRIPT'
tell application "System Events"
  set out to ""
  repeat with pname in {"Finder", "QuickLookUIService", "QuickLook", "loginwindow", "HelpViewer", "System Settings"}
    try
      if exists process (pname as text) then
        tell process (pname as text)
          set out to out & "PROC " & (pname as text) & linefeed
          repeat with w in windows
            try
              set out to out & "  WIN [" & (name of w) & "] pos=" & (position of w as text) & " size=" & (size of w as text) & linefeed
            on error
              set out to out & "  WIN [<unnamed>] pos=? size=?" & linefeed
            end try
          end repeat
        end tell
      end if
    end try
  end repeat
  try
    tell process "Finder"
      tell window 1
        repeat with s in sheets
          set out to out & "SHEET [" & (name of s) & "] pos=" & (position of s as text) & " size=" & (size of s as text) & linefeed
        end repeat
      end tell
    end tell
  end try
  return out
end tell
APPLESCRIPT
}

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; }
cmd_w() { osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1; }

echo "--- GO TO FOLDER ---"
osascript -e 'tell application "Finder" to activate'
osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}'
sleep 1.2
dump "go_to_folder"
esc
sleep 0.5

echo "--- QUICK LOOK ---"
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "Finder"
  activate
  set selection to {item "Sample.png" of folder "FinderCaptureDemo" of home}
end tell
APPLESCRIPT
sleep 0.4
osascript -e 'tell application "System Events" to key code 49'
sleep 1.8
dump "quick_look"
esc
sleep 0.6

echo "--- ABOUT THIS MAC ---"
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events"
  tell process "Finder"
    click menu bar item 1 of menu bar 1
    delay 0.7
    click menu item "About This Mac" of menu 1 of menu bar item 1 of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2.0
dump "about_this_mac"
cmd_w
sleep 0.8

echo "--- FORCE QUIT ---"
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events"
  tell process "Finder"
    click menu bar item 1 of menu bar 1
    delay 0.7
    click menu item "Force Quit" of menu 1 of menu bar item 1 of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
dump "force_quit"
esc
sleep 0.8

echo "--- EMPTY TRASH ---"
printf 'trash me\n' > "$HOME/FinderCaptureDemo/TrashMe.txt"
osascript -e 'tell application "Finder" to delete item "TrashMe.txt" of folder "FinderCaptureDemo" of home' >/dev/null 2>&1
sleep 0.8
osascript -e 'tell application "Finder" to open trash'
sleep 1.2
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events"
  tell process "Finder"
    click menu bar item "Finder" of menu bar 1
    delay 0.7
    click menu item "Empty Trash" of menu 1 of menu bar item "Finder" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
dump "empty_trash"
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events"
  tell process "Finder"
    try
      click button "Cancel" of sheet 1 of window 1
    end try
  end tell
end tell
APPLESCRIPT
esc
sleep 0.8

echo "--- HELP ---"
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events"
  tell process "Finder"
    click menu bar item "Help" of menu bar 1
    delay 0.7
    click menu item "Finder Help" of menu 1 of menu bar item "Help" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2.0
dump "help"
cmd_w
sleep 0.8

echo "=== PROBE DONE $(date -u) ==="
