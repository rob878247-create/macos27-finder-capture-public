#!/bin/bash
# Fifth Freeform probe: coordinate inserts, context-menu windows and geometry.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe5.log") 2>&1

echo "=== FREEFORM PROBE5 $(date -u) theme=${THEME:-light} ==="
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
screencapture -x "$OUT/50_ready.full.png"

dump_ctx() {
  local name="$1"
  "$REPO/winlist" > "$META/winlist_$name.txt" 2>&1
  local geom id
  geom=$(awk -F'\t' '$3=="Freeform" && $2>=100 && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {split($5,a,","); if (a[3]>20 && a[4]>20) {print $5; exit}}' "$META/winlist_$name.txt")
  id=$(awk -F'\t' '$3=="Freeform" && $2>=100 && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {split($5,a,","); if (a[3]>20 && a[4]>20) {print $1; exit}}' "$META/winlist_$name.txt")
  echo "CTX $name id=[$id] geom=[$geom]"
  screencapture -x "$OUT/${name}_full.png"
  if [ -n "$geom" ]; then
    screencapture -x -R"$geom" "$OUT/${name}.png"
  fi
  osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    set out to ""
    try
      set out to out & "PROC MENU " & (name of every menu item of menu 1 as text)
    on error e
      set out to out & "PROCERR " & e
    end try
    try
      set out to out & linefeed & "WIN MENU " & (name of every menu item of menu 1 of front window as text)
    on error e
      set out to out & linefeed & "WINERR " & e
    end try
    return out
  end tell
end tell
APPLESCRIPT
}

echo "=== text box via toolbar coordinate ==="
"$REPO/uiclick" click 564 57 2>&1
sleep 1.2
osascript -e 'tell application "System Events" to keystroke "Freeform"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.7
screencapture -x "$OUT/51_textbox.full.png"
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
dump_ctx "52_textbox_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== shape via menu ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.5
    click menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
    delay 0.7
    click menu item "Oval" of menu 1 of menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
screencapture -x "$OUT/53_shape.full.png"
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
dump_ctx "54_shape_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== sticky via toolbar coordinate ==="
"$REPO/uiclick" click 655 57 2>&1
sleep 1.2
osascript -e 'tell application "System Events" to keystroke "Note"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.7
screencapture -x "$OUT/55_sticky.full.png"
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
dump_ctx "56_sticky_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== table via toolbar coordinate ==="
"$REPO/uiclick" click 698 57 2>&1
sleep 1.5
screencapture -x "$OUT/57_table.full.png"
"$REPO/uiclick" right $((SW/2)) $((SH/2)) 2>&1
sleep 1.0
dump_ctx "58_table_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.6

echo "=== media popover ==="
"$REPO/uiclick" click 746 57 2>&1
sleep 1.5
screencapture -x "$OUT/59_media.full.png"
"$REPO/winlist" > "$META/winlist_media.txt" 2>&1
cat "$META/winlist_media.txt"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.6

echo "=== empty canvas context ==="
"$REPO/uiclick" right 950 620 2>&1
sleep 1.0
dump_ctx "60_canvas_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.5

echo "=== sidebar context ==="
"$REPO/uiclick" right 150 116 2>&1
sleep 1.0
dump_ctx "61_sidebar_ctx"
osascript -e 'tell application "System Events" to key code 53' 2>&1

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files5.txt"
