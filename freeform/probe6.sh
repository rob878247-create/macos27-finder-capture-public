#!/bin/bash
# Sixth Freeform probe: board title, present/share/export/print, panels and library.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe6.log") 2>&1

echo "=== FREEFORM PROBE6 $(date -u) theme=${THEME:-light} ==="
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

# first-run modals
"$REPO/uiclick" click $((SW/2)) $((SH-95)) 2>&1
sleep 3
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
"$REPO/uiclick" click 291 112 2>&1
sleep 1
"$REPO/uiclick" click $((SW/2)) 443 2>&1
sleep 1.5

snap() {
  local name="$1"
  screencapture -x "$OUT/${name}.full.png"
  "$REPO/winlist" > "$META/winlist_${name}.txt" 2>&1
  echo "--- $name ---"
  cat "$META/winlist_${name}.txt"
}

echo "=== rename board ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Edit" of menu bar 1
    delay 0.5
    click menu item "Rename" of menu 1 of menu bar item "Edit" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 36' 2>&1
sleep 1.2
snap "70_renamed"

echo "=== present ==="
"$REPO/uiclick" click 981 57 2>&1
sleep 2.5
snap "71_present"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== share ==="
"$REPO/uiclick" click 948 49 2>&1
sleep 2.5
snap "72_share"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== export board pdf ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "File" of menu bar 1
    delay 0.5
    click menu item 14 of menu 1 of menu bar item "File" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 3
snap "73_export_pdf"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== print board ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "File" of menu bar 1
    delay 0.5
    click menu item 20 of menu 1 of menu bar item "File" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 4
snap "74_print"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== content hub ==="
"$REPO/uiclick" click 471 49 2>&1
sleep 3
snap "75_content_hub"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== generate image ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.5
    click menu item 12 of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 3
snap "76_generate_image"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== link ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.5
    click menu item 15 of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2
snap "77_link"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== choose file ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.5
    click menu item 18 of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 3
snap "78_choose_file"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== font panel ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Format" of menu bar 1
    delay 0.5
    click menu item "Font" of menu 1 of menu bar item "Format" of menu bar 1
    delay 0.5
    click menu item "Show Fonts" of menu 1 of menu item "Font" of menu 1 of menu bar item "Format" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 3
snap "79_fonts"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== colors panel ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Format" of menu bar 1
    delay 0.5
    click menu item "Show Colors" of menu 1 of menu bar item "Format" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 3
snap "80_colors"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== drawing tools ==="
"$REPO/uiclick" click 499 57 2>&1
sleep 2.5
snap "81_drawing"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1.5

echo "=== scenes ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.5
    click menu item "Scenes" of menu 1 of menu bar item "View" of menu bar 1
    delay 0.5
    click menu item "Add Scene" of menu 1 of menu item "Scenes" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2.5
snap "82_scenes"

echo "=== settings ==="
osascript -e 'tell application "System Events" to keystroke "," using command down' 2>&1
sleep 2
snap "83_settings"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 1

echo "=== close board / library ==="
osascript -e 'tell application "System Events" to keystroke "w" using command down' 2>&1
sleep 3
snap "84_after_close"
osascript -e 'tell application "System Events" to keystroke "n" using {command down, shift down}' 2>&1
sleep 2
snap "85_new_window"

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files6.txt"
