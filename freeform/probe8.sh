#!/bin/bash
# Eighth Freeform probe: clean-board menus (normal/Option/shape/table),
# board-specific panels, scenes, tabs, full screen, library views and Help.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe8.log") 2>&1

echo "=== FREEFORM PROBE8 $(date -u) theme=${THEME:-light} ==="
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

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.3; }
esc2() { esc; esc; }
snap() { screencapture -x "$OUT/$1.full.png"; echo "SNAP $1"; }

# prepare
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
# rename
"$REPO/uiclick" click 330 57 2>&1
sleep 0.8
osascript -e 'tell application "System Events" to keystroke "a" using command down' 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 36' 2>&1
sleep 1.0
snap "80_board"
osascript "$ROOT/ff_axdump.applescript" "$META/board" 8 Freeform 2>&1 | tail -3

echo "=== menu dump board normal ==="
osascript "$ROOT/ff_menu_dump.applescript" Freeform > "$META/menus_board.txt" 2>&1
echo "=== menu dump board option ==="
osascript "$ROOT/ff_menu_dump.applescript" Freeform option > "$META/menus_board_option.txt" 2>&1
grep -c '^==' "$META/menus_board.txt" "$META/menus_board_option.txt"

echo "=== shape selected ==="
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
"$REPO/uiclick" click 625 384 2>&1
sleep 0.5
snap "81_shape"
osascript "$ROOT/ff_menu_dump.applescript" Freeform > "$META/menus_shape.txt" 2>&1
osascript "$ROOT/ff_menu_dump.applescript" Freeform option > "$META/menus_shape_option.txt" 2>&1
grep -c '^==' "$META/menus_shape.txt" "$META/menus_shape_option.txt"

echo "=== table selected ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Insert" of menu bar 1
    delay 0.4
    click menu item "Table" of menu 1 of menu bar item "Insert" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.2
esc
"$REPO/uiclick" click 660 384 2>&1
sleep 0.5
snap "82_table"
osascript "$ROOT/ff_menu_dump.applescript" Freeform > "$META/menus_table.txt" 2>&1
grep -c '^==' "$META/menus_table.txt"

echo "=== content hub from board ==="
# click somewhere neutral first
"$REPO/uiclick" click 950 700 2>&1
sleep 0.4
"$REPO/uiclick" click 474 57 2>&1
sleep 3
snap "83_hub"
osascript "$ROOT/ff_axdump.applescript" "$META/hub" 8 Freeform 2>&1 | tail -3
for x in 406 499 539 579 619; do
  "$REPO/uiclick" click $x 106 2>&1
  sleep 1.5
  snap "84_hub_$x"
done
"$REPO/uiclick" click 30 68 2>&1
sleep 1.0

echo "=== scenes ==="
# empty the board first with undo
esc2
for i in 1 2 3 4 5; do osascript -e 'tell application "System Events" to keystroke "z" using command down' 2>&1; sleep 0.3; done
snap "85_empty_again"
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
snap "86_scene_dialog"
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
snap "87_scene_after"
# show scene navigator button
"$REPO/uiclick" click 416 673 2>&1
sleep 1.2
snap "88_scene_navigator"

echo "=== tabs from board ==="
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
snap "89_tabs_board"

echo "=== full screen board ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "Enter Full Screen" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 2
snap "90_fullscreen_board"
osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' 2>&1
sleep 2

echo "=== share from board ==="
"$REPO/uiclick" click 948 57 2>&1
sleep 1.5
snap "91_share_board"
esc

echo "=== new board from board ==="
"$REPO/uiclick" click 981 57 2>&1
sleep 1.5
snap "92_new_board"

echo "=== library ==="
"$REPO/uiclick" click 278 57 2>&1
sleep 2.0
snap "93_library"
osascript "$ROOT/ff_axdump.applescript" "$META/library" 8 Freeform 2>&1 | tail -3
osascript -e 'tell application "System Events" to tell process "Freeform" to get {name, position, size} of every window' 2>&1
# list view via menu
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "as List" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.2
snap "94_library_list"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "View" of menu bar 1
    delay 0.4
    click menu item "as Icons" of menu 1 of menu bar item "View" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.2
snap "95_library_icons"
# card context + move to submenu
"$REPO/uiclick" right 400 220 2>&1
sleep 1.0
snap "96_card_ctx"
osascript -e 'tell application "System Events" to key code 125' 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 125' 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 124' 2>&1
sleep 1.0
snap "97_card_move_to"
esc2
# new folder
"$REPO/uiclick" click 184 57 2>&1
sleep 1.2
snap "98_new_folder"
osascript "$ROOT/ff_axdump.applescript" "$META/newfolder" 8 Freeform 2>&1 | tail -3
esc2

echo "=== help dialogs ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Help" of menu bar 1
    delay 0.4
    click menu item "What’s New in Freeform" of menu 1 of menu bar item "Help" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "99_whats_new_help"
esc
sleep 0.8
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Help" of menu bar 1
    delay 0.4
    click menu item "Welcome to Freeform" of menu 1 of menu bar item "Help" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.5
snap "100_welcome_help"
esc

echo "=== about close test ==="
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    click menu bar item "Freeform" of menu bar 1
    delay 0.4
    click menu item "About Freeform" of menu 1 of menu bar item "Freeform" of menu bar 1
  end tell
end tell
APPLESCRIPT
sleep 1.2
snap "101_about"
osascript <<'APPLESCRIPT' 2>&1
tell application "System Events"
  tell process "Freeform"
    try
      click button 1 of window "Freeform"
    on error e
      return "CLOSEERR " & e
    end try
  end tell
end tell
APPLESCRIPT
sleep 0.8
snap "102_after_about_close"

echo "=== done ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files8.txt"
