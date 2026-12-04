#!/bin/bash
# Probe Freeform availability, UI tree and basic window/menu geometry on the runner.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe.log") 2>&1

echo "=== FREEFORM PROBE $(date -u) ==="
sw_vers
echo "=== app locations ==="
for p in /System/Applications/Freeform.app /Applications/Freeform.app; do
  [ -d "$p" ] && echo "FOUND $p" && defaults read "$p/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null && defaults read "$p/Contents/Info.plist" CFBundleVersion 2>/dev/null
done
mdfind "kMDItemCFBundleIdentifier == 'com.apple.freeform'" 2>/dev/null | head -5

echo "=== launch ==="
open -a Freeform 2>&1 || open -b com.apple.freeform 2>&1
sleep 4
pgrep -lx Freeform || true
screencapture -x "$OUT/00_first_launch.full.png"
echo "shot exit=$?"

echo "=== window list ==="
"$REPO/winlist" 2>&1 | head -30

echo "=== AX dump ==="
osascript "$ROOT/ff_axdump.applescript" "$META" 8 Freeform 2>&1 | tail -5

echo "=== menu bar items ==="
osascript -e 'tell application "System Events" to tell process "Freeform" to get name of every menu bar item of menu bar 1' 2>&1

echo "=== File menu ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set frontmost to true
    click menu bar item "File" of menu bar 1
    delay 1.2
    set itemNames to name of every menu item of menu 1 of menu bar item "File" of menu bar 1
    set p to position of menu 1 of menu bar item "File" of menu bar 1
    set s to size of menu 1 of menu bar item "File" of menu bar 1
    set msg to "items: " & (itemNames as text) & linefeed & "pos: " & (p as text) & " size: " & (s as text)
    return msg
  end tell
end tell
APPLESCRIPT
screencapture -x "$OUT/01_file_menu.full.png"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.5

echo "=== new board ==="
osascript -e 'tell application "Freeform" to activate' 2>&1
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "n" using command down' 2>&1
sleep 3
screencapture -x "$OUT/02_new_board.full.png"
"$REPO/winlist" 2>&1 | head -20
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1

echo "=== toolbar ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      set btns to every button of toolbar 1 of front window
      set out to ""
      repeat with b in btns
        set out to out & (name of b) & " | " & (description of b) & linefeed
      end repeat
      return out
    on error e
      return "TOOLBARERR " & e
    end try
  end tell
end tell
APPLESCRIPT

echo "=== settings menu item ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Freeform" of menu bar 1
    delay 0.8
    return name of every menu item of menu 1 of menu bar item "Freeform" of menu bar 1
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files.txt"
