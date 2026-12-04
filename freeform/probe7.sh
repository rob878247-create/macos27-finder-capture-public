#!/bin/bash
# Seventh Freeform probe: object context menus, library, tabs, scenes,
# full screen, panels and secondary dialogs.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe7.log") 2>&1

echo "=== FREEFORM PROBE7 $(date -u) theme=${THEME:-light} ==="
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

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
esc2() { esc; esc; }

snap() {
  local name="$1"
  screencapture -x "$OUT/${name}.full.png"
  "$REPO/winlist" > "$META/winlist_${name}.txt" 2>&1
  local geom
  geom=$(awk -F'\t' '$3=="Freeform" && $2==0 && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {split($5,a,","); if (a[3]>=900 && a[4]>=500) {print $5; exit}}' "$META/winlist_${name}.txt")
  if [ -n "$geom" ]; then screencapture -x -R"$geom" "$OUT/${name}.png"; fi
  echo "SNAP $name geom=[$geom]"
}

snap_ctx() {
  local name="$1"
  screencapture -x "$OUT/${name}.full.png"
  "$REPO/winlist" > "$META/winlist_${name}.txt" 2>&1
  local geom
  geom=$(awk -F'\t' '$3=="Freeform" && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {split($5,a,","); if (a[3]>=80 && a[3]<900 && a[4]>=30) {print $5; exit}}' "$META/winlist_${name}.txt")
  if [ -n "$geom" ]; then screencapture -x -R"$geom" "$OUT/${name}.png"; fi
  echo "CTX $name geom=[$geom]"
}

click_menu() {
  local menu="$1"; shift
  osascript <<APPLESCRIPT
tell application "System Events"
  tell process "Freeform"
    click menu bar item "$menu" of menu bar 1
    delay 0.45
    click menu item "$1" of menu 1 of menu bar item "$menu" of menu bar 1
  end tell
end tell
APPLESCRIPT
  sleep 0.7
}

# ---------- prepare ----------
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
"$REPO/uiclick" click 700 300 2>&1
sleep 0.8
"$REPO/uiclick" click $((SW/2)) 443 2>&1
sleep 1.2
esc2
snap "80_clean"

# ---------- rename board via title ----------
"$REPO/uiclick" click 330 57 2>&1
sleep 0.8
screencapture -x "$OUT/81_title_edit.full.png"
osascript -e 'tell application "System Events" to keystroke "a" using command down' 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' 2>&1
sleep 0.5
screencapture -x "$OUT/82_title_typed.full.png"
osascript -e 'tell application "System Events" to key code 36' 2>&1
sleep 0.8
snap "83_renamed"

# ---------- object inserts ----------
insert_text() { "$REPO/uiclick" click 564 57 2>&1; sleep 1.0; }
insert_sticky() { "$REPO/uiclick" click 655 57 2>&1; sleep 1.0; }
insert_table() { "$REPO/uiclick" click 700 57 2>&1; sleep 1.2; }

echo "=== text box object ==="
insert_text
osascript -e 'tell application "System Events" to keystroke "Hello Freeform"' 2>&1
sleep 0.5
esc
screencapture -x "$OUT/84_text_selected.full.png"
"$REPO/uiclick" right 512 384 2>&1
sleep 1.0
snap_ctx "85_text_object_ctx"
# AutoFill submenu via keyboard
osascript -e 'tell application "System Events" to key code 125' 2>&1
sleep 0.4
screencapture -x "$OUT/86_text_ctx_autofill_full.full.png"
"$REPO/winlist" > "$META/winlist_86_text_ctx_autofill.txt" 2>&1
G=$(awk -F'\t' '$3=="Freeform" && $5 ~ /^[0-9]+,[0-9]+,[0-9]+,[0-9]+$/ {split($5,a,","); if (a[3]>=80 && a[3]<900 && a[4]>=30) {print $5; exit}}' "$META/winlist_86_text_ctx_autofill.txt")
[ -n "$G" ] && screencapture -x -R"$G" "$OUT/86_text_ctx_autofill.png"
esc2
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events" to tell process "Freeform" to click menu bar item "Edit" of menu bar 1
delay 0.3
tell application "System Events" to tell process "Freeform" to click menu item "Delete" of menu 1 of menu bar item "Edit" of menu bar 1
APPLESCRIPT
sleep 0.6

echo "=== sticky object ==="
insert_sticky
osascript -e 'tell application "System Events" to keystroke "Note"' 2>&1
sleep 0.5
esc
screencapture -x "$OUT/87_sticky_selected.full.png"
"$REPO/uiclick" right 632 384 2>&1
sleep 1.0
snap_ctx "88_sticky_object_ctx"
esc2
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.5

echo "=== shape object ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.4
    click menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
    delay 0.4
    click menu item "Rectangle" of menu 1 of menu item "Shape" of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.0
esc
screencapture -x "$OUT/89_shape_selected.full.png"
"$REPO/uiclick" dblclick 625 384 2>&1
sleep 1.0
screencapture -x "$OUT/90_shape_doubleclick.full.png"
esc
"$REPO/uiclick" right 625 384 2>&1
sleep 1.0
snap_ctx "91_shape_object_ctx"
esc2
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.5

echo "=== table object ==="
insert_table
esc
screencapture -x "$OUT/92_table_selected.full.png"
"$REPO/uiclick" right 660 384 2>&1
sleep 1.0
snap_ctx "93_table_object_ctx"
esc2
"$REPO/uiclick" click 660 384 2>&1
sleep 0.4
"$REPO/uiclick" right 660 384 2>&1
sleep 1.0
snap_ctx "94_table_cell_ctx"
esc2
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.5

echo "=== image object ==="
screencapture -x -R100,100,260,180 /tmp/ff_sample.png 2>&1
click_menu Insert "Choose File"
sleep 2.5
screencapture -x "$OUT/95_open_panel.full.png"
osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}' 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "/tmp/ff_sample.png"' 2>&1
sleep 0.5
osascript -e 'tell application "System Events" to key code 36' 2>&1
sleep 1.2
osascript -e 'tell application "System Events" to key code 36' 2>&1
sleep 1.5
snap "96_image_inserted"
esc
"$REPO/uiclick" right 512 384 2>&1
sleep 1.0
snap_ctx "97_image_object_ctx"
esc2
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.5

echo "=== drawing object ==="
"$REPO/uiclick" click 518 57 2>&1
sleep 0.8
"$REPO/uiclick" drag 450 300 620 450 2>&1
sleep 1.0
screencapture -x "$OUT/98_drawing.full.png"
"$REPO/uiclick" click 518 57 2>&1
sleep 0.6
esc
"$REPO/uiclick" right 535 375 2>&1
sleep 1.0
snap_ctx "99_drawing_ctx"
esc2
osascript -e 'tell application "System Events" to key code 51' 2>&1
sleep 0.5

echo "=== canvas context ==="
esc2
"$REPO/uiclick" click 950 620 2>&1
sleep 0.4
"$REPO/uiclick" right 950 620 2>&1
sleep 1.0
snap_ctx "100_canvas_ctx"
esc2

echo "=== sidebar context ==="
"$REPO/uiclick" right 150 116 2>&1
sleep 1.0
snap_ctx "101_sidebar_ctx"
esc2

echo "=== library ==="
"$REPO/uiclick" click 278 57 2>&1
sleep 2.0
snap "102_library"
osascript "$ROOT/ff_axdump.applescript" "$META/library" 8 Freeform 2>&1 | tail -3
# card context
"$REPO/uiclick" right 400 220 2>&1
sleep 1.0
snap_ctx "103_library_card_ctx"
esc2
# view modes
"$REPO/uiclick" click 611 57 2>&1
sleep 1.0
snap "104_library_view2"
"$REPO/uiclick" click 651 57 2>&1
sleep 1.0
snap "105_library_view3"
# search
"$REPO/uiclick" click 764 57 2>&1
sleep 0.5
osascript -e 'tell application "System Events" to keystroke "Freeform"' 2>&1
sleep 1.0
snap "106_library_search"
esc
# new folder
"$REPO/uiclick" click 184 57 2>&1
sleep 1.2
snap "107_new_folder"
osascript "$ROOT/ff_axdump.applescript" "$META/newfolder" 8 Freeform 2>&1 | tail -3
esc2
# sidebar sections
"$REPO/uiclick" click 100 154 2>&1
sleep 1.0
snap "108_recents"
"$REPO/uiclick" click 100 190 2>&1
sleep 1.0
snap "109_shared"
"$REPO/uiclick" click 100 226 2>&1
sleep 1.0
snap "110_favorites"
"$REPO/uiclick" click 100 118 2>&1
sleep 1.0

echo "=== tabs ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "Show Tab Bar" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.0
osascript -e 'tell application "System Events" to keystroke "t" using command down' 2>&1
sleep 1.5
snap "111_tabs"
esc
"$REPO/uiclick" right 420 90 2>&1
sleep 1.0
snap_ctx "112_tab_ctx"
esc2

echo "=== scenes ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "Scenes" of menu 1 of menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "Add Scene" of menu 1 of menu item "Scenes" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.2
snap "113_scene_dialog"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button "Add Scene" of window 1
    on error
      try
        click button "Add Scene" of sheet 1 of front window
      end try
    end try
  end tell
end tell
APPLESCRIPT
sleep 1.2
snap "114_scene_navigator"

echo "=== full screen ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "Enter Full Screen" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2.0
snap "115_fullscreen"
osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' 2>&1
sleep 2.0

echo "=== settings ==="
osascript -e 'tell application "System Events" to keystroke "," using command down' 2>&1
sleep 1.5
snap "116_settings"
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
esc

echo "=== about ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Freeform" of menu bar 1
    delay 0.4
    click menu item 1 of menu 1 of menu bar item "Freeform" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "117_about"
esc
osascript -e 'tell application "System Events" to key code 53' 2>&1
sleep 0.8

echo "=== privacy ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Freeform" of menu bar 1
    delay 0.4
    click menu item "Privacy & Analytics" of menu 1 of menu bar item "Freeform" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "118_privacy"
esc

echo "=== content hub ==="
"$REPO/uiclick" click 474 57 2>&1
sleep 2.5
snap "119_content_hub"
for x in 406 499 539 579 619; do
  "$REPO/uiclick" click $x 106 2>&1
  sleep 1.2
  snap "120_hub_tab_$x"
done
"$REPO/uiclick" click 30 68 2>&1
sleep 1.0

echo "=== colors ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Format" of menu bar 1
    delay 0.4
    click menu item "Show Colors" of menu 1 of menu bar item "Format" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "121_colors"
for x in 39 81 123 165 207; do
  "$REPO/uiclick" click $x 295 2>&1
  sleep 0.8
  snap "122_colors_tab_$x"
done
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button 1 of window "Colors"
    end try
  end tell
end tell
APPLESCRIPT
sleep 0.8

echo "=== fonts ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Format" of menu bar 1
    delay 0.4
    click menu item "Font" of menu 1 of menu bar item "Format" of menu bar 1
    delay 0.4
    click menu item "Show Fonts" of menu 1 of menu item "Font" of menu 1 of menu bar item "Format" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "123_fonts"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button 1 of window "Fonts"
    end try
  end tell
end tell
APPLESCRIPT
sleep 0.8

echo "=== share ==="
"$REPO/uiclick" click 948 57 2>&1
sleep 1.5
snap "124_share"
esc

echo "=== new board ==="
"$REPO/uiclick" click 981 57 2>&1
sleep 1.5
snap "125_new_board"

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files7.txt"
