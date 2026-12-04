#!/bin/bash
# Third Freeform probe: onboarding dismissal, menus/submenus, toolbar inserts,
# context menus and settings.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe3.log") 2>&1

echo "=== FREEFORM PROBE3 $(date -u) theme=${THEME:-light} ==="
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

screencapture -x "$OUT/20_welcome.full.png"
"$REPO/uiclick" click $((SW/2)) $((SH-95)) 2>&1
sleep 3
screencapture -x "$OUT/21_whats_new.full.png"
# Dismiss What's New sheet.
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
# Dismiss the Create Folders tip.
"$REPO/uiclick" click 291 112 2>&1
sleep 1
screencapture -x "$OUT/22_board_clean.full.png"
echo "=== windows clean ==="
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
"$REPO/winlist" 2>&1 | head -20
osascript "$ROOT/ff_axdump.applescript" "$META/clean" 8 Freeform 2>&1 | tail -3

echo "=== menu dump ==="
osascript "$ROOT/ff_menu_dump.applescript" Freeform > "$META/menus.txt" 2>&1
tail -5 "$META/menus.txt"

echo "=== sidebar toggle ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Sidebar" of toolbar 1 of front window
    on error e
      return "SIDEBARERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.2
screencapture -x "$OUT/23_sidebar_hidden.full.png"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Sidebar" of toolbar 1 of front window
    on error e
      return "SIDEBARERR2 " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.2

echo "=== settings ==="
osascript -e 'tell application "System Events" to keystroke "," using command down' 2>&1
sleep 2
screencapture -x "$OUT/24_settings.full.png"
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
osascript "$ROOT/ff_axdump.applescript" "$META/settings" 8 Freeform 2>&1 | tail -3
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.5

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
sleep 0.6
screencapture -x "$OUT/25_textbox.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/textbox" 8 Freeform 2>&1 | tail -3
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
screencapture -x "$OUT/26_textbox_ctx.full.png"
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
osascript -e 'tell application "System Events" to keystroke "z" using command down' 2>&1
sleep 1

echo "=== insert shape picker ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Insert Shape" of toolbar 1 of front window
    on error e
      return "SHAPEERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.5
screencapture -x "$OUT/27_shape_picker.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/shape_picker" 8 Freeform 2>&1 | tail -3
osascript -e 'tell application "System Events" to key code 53' 2>&1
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
sleep 0.6
screencapture -x "$OUT/28_sticky.full.png"
osascript "$ROOT/ff_axdump.applescript" "$META/sticky" 8 Freeform 2>&1 | tail -3
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
screencapture -x "$OUT/29_sticky_ctx.full.png"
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

echo "=== empty canvas context ==="
"$REPO/uiclick" right 950 620 2>&1
sleep 1.0
screencapture -x "$OUT/30_canvas_ctx.full.png"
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

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files3.txt"
