#!/bin/bash
# Fourth Freeform probe: dismiss all first-run modals, then test editing,
# context menus and settings.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe4.log") 2>&1

echo "=== FREEFORM PROBE4 $(date -u) theme=${THEME:-light} ==="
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

# 1. Welcome
"$REPO/uiclick" click $((SW/2)) $((SH-95)) 2>&1
sleep 3
# 2. What's New
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Continue" of sheet 1 of front window
    on error
      try
        click button "Continue" of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
sleep 2
# 3. Create Folders tip
"$REPO/uiclick" click 291 112 2>&1
sleep 1
# 4. iCloud syncing prompt: Not Now
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Not Now" of window 1
    on error e
      return "ICLOUDERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.5
# Fallback coordinate for Not Now
"$REPO/uiclick" click $((SW/2)) 443 2>&1
sleep 1
screencapture -x "$OUT/40_board_ready.full.png"
echo "=== windows ready ==="
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
"$REPO/winlist" 2>&1 | head -20
osascript "$ROOT/ff_axdump.applescript" "$META/ready" 8 Freeform 2>&1 | tail -3

echo "=== toolbar buttons ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set out to ""
    try
      repeat with b in (every button of toolbar 1 of front window)
        set out to out & "BTN " & (description of b) & " | " & (name of b) & linefeed
      end repeat
      repeat with b in (every menu button of toolbar 1 of front window)
        set out to out & "MBTN " & (description of b) & " | " & (name of b) & linefeed
      end repeat
    on error e
      set out to out & "ERR " & e
    end try
    return out
  end tell
end tell
APPLESCRIPT

echo "=== insert text box ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Insert Text Box" of toolbar 1 of front window
    on error e
      return "TEXTERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.2
osascript -e 'tell application "System Events" to keystroke "Freeform"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.7
screencapture -x "$OUT/41_textbox.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/textbox" 8 Freeform 2>&1 | tail -3
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
screencapture -x "$OUT/42_textbox_ctx.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      return "CTX " & (name of every menu item of menu 1 as text)
    on error e
      return "CTXERR " & e
    end try
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== insert shape via menu ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.5
    click menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
    delay 0.7
    click menu item "Rectangle" of menu 1 of menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
screencapture -x "$OUT/43_shape.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/shape" 8 Freeform 2>&1 | tail -3
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
screencapture -x "$OUT/44_shape_ctx.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      return "CTX " & (name of every menu item of menu 1 as text)
    on error e
      return "CTXERR " & e
    end try
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== insert sticky note ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Insert Sticky Note" of toolbar 1 of front window
    on error e
      return "STICKYERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.2
osascript -e 'tell application "System Events" to keystroke "Note"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.7
screencapture -x "$OUT/45_sticky.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/sticky" 8 Freeform 2>&1 | tail -3
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
screencapture -x "$OUT/46_sticky_ctx.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      return "CTX " & (name of every menu item of menu 1 as text)
    on error e
      return "CTXERR " & e
    end try
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== empty canvas context ==="
"$REPO/uiclick" right 950 620 2>&1
sleep 1.0
screencapture -x "$OUT/47_canvas_ctx.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      return "CTX " & (name of every menu item of menu 1 as text)
    on error e
      return "CTXERR " & e
    end try
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== sidebar context ==="
"$REPO/uiclick" right 150 116 2>&1
sleep 1.0
screencapture -x "$OUT/48_sidebar_ctx.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      return "CTX " & (name of every menu item of menu 1 as text)
    on error e
      return "CTXERR " & e
    end try
  end tell
end tell
APPLESCRIPT
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== settings ==="
osascript -e 'tell application "System Events" to keystroke "," using command down' 2>&1
sleep 2
screencapture -x "$OUT/49_settings.full.png"
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
osascript "$ROOT/ff_axdump.applescript" "$META/settings" 8 Freeform 2>&1 | tail -3
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files4.txt"
