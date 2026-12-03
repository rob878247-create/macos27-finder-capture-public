#!/bin/bash
# Probe: does the macOS 27 runner have a live GUI, working screencapture and AX access?
set -uo pipefail
mkdir -p out
exec > >(tee out/diag.txt) 2>&1

echo "=== date ==="; date
echo "=== sw_vers ==="; sw_vers
echo "=== whoami / id ==="; whoami; id
echo "=== console user ==="; stat -f%Su /dev/console
echo "=== Finder running ==="; pgrep -lx Finder || true
echo "=== WindowServer ==="; pgrep -lx WindowServer || true
echo "=== displays ==="; system_profiler SPDisplaysDataType 2>/dev/null | sed -n '1,40p'
echo "=== screencapture ==="
screencapture -x out/screen.png; echo "exit=$?"
ls -l out/screen.png 2>/dev/null || true
sips -g pixelWidth -g pixelHeight out/screen.png 2>/dev/null || true

echo "=== activate Finder ==="
osascript -e 'tell application "Finder" to activate' 2>&1
sleep 2
screencapture -x out/finder_desktop.png; echo "exit=$?"

echo "=== menu bar items ==="
osascript -e 'tell application "System Events" to tell process "Finder" to get name of every menu bar item of menu bar 1' 2>&1

echo "=== open File menu + list items + bounds ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    click menu bar item "File" of menu bar 1
    delay 1.2
    set itemNames to name of every menu item of menu 1 of menu bar item "File" of menu bar 1
    set p to position of menu 1 of menu bar item "File" of menu bar 1
    set s to size of menu 1 of menu bar item "File" of menu bar 1
    set msg to "items: " & (itemNames as text) & linefeed & "pos: " & (p as text) & " size: " & (s as text)
    key code 53
    return msg
  end tell
end tell
APPLESCRIPT
echo "--- now screenshot with menu open ---"
osascript -e 'tell application "System Events" to tell process "Finder" to click menu bar item "File" of menu bar 1' 2>&1
sleep 0.6
screencapture -x out/menu_file_full.png; echo "exit=$?"
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== screenshot via osascript do shell script ==="
osascript -e 'do shell script "screencapture -x ' "$PWD" '/out/via_osascript.png"' 2>&1
ls -l out/via_osascript.png 2>/dev/null || true

echo "=== done ==="
