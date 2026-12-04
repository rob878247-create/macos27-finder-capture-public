#!/bin/bash
# Second Freeform probe: dismiss onboarding, inspect board library, new board,
# toolbar, menus and settings.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe2.log") 2>&1

echo "=== FREEFORM PROBE2 $(date -u) ==="
if [ "${THEME:-light}" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1.5
open -a Freeform
sleep 4
DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}'); SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
echo "SCREEN ${SW}x${SH}"

screencapture -x "$OUT/10_launch.full.png"
# Welcome screen: click Continue near the bottom centre.
"$REPO/uiclick" click $((SW/2)) $((SH-95)) 2>&1
sleep 4
screencapture -x "$OUT/11_after_continue.full.png"
echo "=== windows after continue ==="
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
"$REPO/winlist" 2>&1 | head -20

echo "=== AX after continue ==="
osascript "$ROOT/ff_axdump.applescript" "$META/after_continue" 8 Freeform 2>&1 | tail -3

echo "=== new board ==="
osascript -e 'tell application "Freeform" to activate' 2>&1
osascript -e 'tell application "System Events" to keystroke "n" using command down' 2>&1
sleep 3
screencapture -x "$OUT/12_new_board.full.png"
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
"$REPO/winlist" 2>&1 | head -20

echo "=== AX new board ==="
osascript "$ROOT/ff_axdump.applescript" "$META/new_board" 8 Freeform 2>&1 | tail -3

echo "=== toolbar/UI elements ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set out to ""
    try
      set w to front window
      set out to out & "WINDOW " & (name of w) & " " & ((position of w) as text) & " " & ((size of w) as text) & linefeed
      repeat with e in (UI elements of w)
        set out to out & "TOP " & (role of e) & " name=[" & (name of e) & "] desc=[" & (description of e) & "]" & linefeed
      end repeat
    on error err
      set out to out & "ERR " & err
    end try
    return out
  end tell
end tell
APPLESCRIPT

echo "=== all menus ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set out to ""
    repeat with bi from 1 to count of menu bar items of menu bar 1
      set mb to menu bar item bi of menu bar 1
      set nm to name of mb
      set out to out & "== " & nm & " ==" & linefeed
      try
        set out to out & (name of every menu item of menu 1 of mb as text) & linefeed
      on error e
        set out to out & "ERR " & e & linefeed
      end try
    end repeat
    return out
  end tell
end tell
APPLESCRIPT

echo "=== File menu bounds/items ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set frontmost to true
    click menu bar item "File" of menu bar 1
    delay 0.8
    set p to position of menu 1 of menu bar item "File" of menu bar 1
    set s to size of menu 1 of menu bar item "File" of menu bar 1
    set out to "pos=" & (p as text) & " size=" & (s as text) & linefeed
    set out to out & (name of every menu item of menu 1 of menu bar item "File" of menu bar 1 as text)
    key code 53
    return out
  end tell
end tell
APPLESCRIPT

echo "=== Settings ==="
osascript -e 'tell application "System Events" to keystroke "," using command down' 2>&1
sleep 3
screencapture -x "$OUT/13_settings.full.png"
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
osascript "$ROOT/ff_axdump.applescript" "$META/settings" 8 Freeform 2>&1 | tail -3
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files2.txt"
