#!/bin/bash
# Capture the complete Freeform static state set for one appearance.
# Usage: THEME=light|dark ./freeform/capture_static.sh
# Output: freeform/out/collection/<area>/<Light|Dark>/...
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
THEME="${THEME:-light}"
if [ "$THEME" = "dark" ]; then THEME_DIR="Dark"; else THEME_DIR="Light"; fi
OUT="$ROOT/out/collection"
META="$ROOT/out/_meta_static_$THEME"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/static.log") 2>&1

echo "=== FREEFORM STATIC $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1.5

DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}'); SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
echo "SCREEN ${SW}x${SH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1; sleep 0.35; }
esc2() { esc; esc; }
click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
dbl() { "$TOOLS/uiclick" dblclick "$1" "$2" >/dev/null 2>&1; }
right() { "$TOOLS/uiclick" right "$1" "$2" >/dev/null 2>&1; }
drag() { "$TOOLS/uiclick" drag "$1" "$2" "$3" "$4" >/dev/null 2>&1; }
move() { "$TOOLS/uiclick" move "$1" "$2" >/dev/null 2>&1; }

front_wid() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {print $1; exit}'
}
overlay_wid() {
  # Panels and the Content Hub are layer-3 Freeform windows; ordinary dialogs
  # and the board are layer 0. Prefer a large overlay when one is frontmost.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2>=1 && $2<100 {split($5,a,","); if (a[3]>=100 && a[4]>=100) {print $1; exit}}'
}
overlay_geom() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2>=1 && $2<100 {split($5,a,","); if (a[3]>=100 && a[4]>=100) {print $5; exit}}'
}
small_geom() {
  # Topmost standalone Freeform dialog/sheet: layer 0, smaller than the board.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]<950 || a[4]<650) {print $5; exit}}'
}
wait_small_geom() {
  # Wait up to ~5 s for a small dialog/sheet to appear, then print its geometry.
  local i g
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    g=$(small_geom)
    if [ -n "$g" ]; then
      printf '%s' "$g"
      return
    fi
    sleep 0.4
  done
  printf ''
}
front_geom() {
  osascript <<'APPLESCRIPT' 2>/dev/null
tell application "System Events" to tell process "Freeform"
  try
    set p to position of front window
    set s to size of front window
    return (item 1 of p as text) & "," & (item 2 of p as text) & "," & (item 1 of s as text) & "," & (item 2 of s as text)
  on error
    return ""
  end try
end tell
APPLESCRIPT
}
sheet_geom() {
  osascript <<'APPLESCRIPT' 2>/dev/null
tell application "System Events" to tell process "Freeform"
  try
    set p to position of sheet 1 of front window
    set s to size of sheet 1 of front window
    return (item 1 of p as text) & "," & (item 2 of p as text) & "," & (item 1 of s as text) & "," & (item 2 of s as text)
  on error
    return ""
  end try
end tell
APPLESCRIPT
}

shot() {
  local area="$1" name="$2" mode="${3:-win}"
  local dir="$OUT/$area/$THEME_DIR"
  mkdir -p "$dir"
  screencapture -x "$dir/${name}.full.png"
  local geom="" wid=""
  case "$mode" in
    win)
      wid=$(front_wid)
      if [ -n "$wid" ]; then
        screencapture -x -o -l "$wid" "$dir/${name}.png" 2>/dev/null || true
      fi
      geom=$(front_geom)
      ;;
    dialog)
      geom=$(overlay_geom)
      if [ -z "$geom" ]; then
        geom=$(sheet_geom)
      fi
      if [ -n "$geom" ]; then
        screencapture -x -R"$geom" "$dir/${name}.png" 2>/dev/null || true
      else
        geom=$(small_geom)
        [ -z "$geom" ] && geom=$(front_geom)
        if [ -n "$geom" ]; then
          screencapture -x -R"$geom" "$dir/${name}.png" 2>/dev/null || true
        fi
      fi
      ;;
    sheet)
      geom=$(sheet_geom)
      if [ -n "$geom" ]; then
        screencapture -x -R"$geom" "$dir/${name}.png" 2>/dev/null || true
      fi
      ;;
    none) ;;
  esac
  "$TOOLS/winlist" > "$META/winlist_${name}.txt" 2>&1 || true
  echo -e "$area/$THEME_DIR/$name\t$mode\t$geom\t$wid" >> "$META/states.tsv"
  echo "SHOT $area/$name mode=$mode geom=$geom wid=$wid"
}

menu_click() {
  local menu="$1" item="$2"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$item" of menu 1 of menu bar item "$menu" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.5
}
menu_sub() {
  local menu="$1" sub="$2" item="$3"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
  delay 0.35
  click menu item "$item" of menu 1 of menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.5
}
app_menu() {
  local item="$1"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "Freeform" of menu bar 1
  delay 0.35
  click menu item "$item" of menu 1 of menu bar item "Freeform" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.5
}
click_button() {
  local label="$1"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "$label" of sheet 1 of front window
  on error
    try
      click button "$label" of front window
    end try
  end try
end tell
APPLESCRIPT
  sleep 0.5
}
close_panel() {
  local label="$1"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button 1 of window "$label"
  on error
    try
      click button 1 of window 1
    end try
  end try
end tell
APPLESCRIPT
  sleep 0.5
}
dismiss_banner() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "OK" of front window
  on error
    try
      click button "OK" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
  sleep 0.3
  # The premium banner's OK sits at the top-right of the board; AX windows
  # are not exposed on this runner, so use the known position as fallback.
  click 964 110; sleep 0.4
  esc; sleep 0.3
}
normalize_window() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    set position of front window to {12, 31}
    set size of front window to {1000, 677}
  end try
end tell
APPLESCRIPT
  sleep 0.6
}
cleanup_objects() {
  # Escape any edit/drawing mode, delete the current selection, then select all
  # on the canvas and delete again. Direct keyboard commands are more reliable
  # than menu clicks right after a context menu closes.
  esc2
  sleep 0.2
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.3
  click 250 620; sleep 0.3
  osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
  sleep 0.35
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.5
  click 250 620; sleep 0.25
  osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
  sleep 0.3
  osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
  sleep 0.5
  esc2
}
select_object() {
  click 850 560; sleep 0.4
  click "$1" "$2"; sleep 0.5
}
show_sidebar() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "View" of menu bar 1
  delay 0.3
  if exists menu item "Show Sidebar" of menu 1 of menu bar item "View" of menu bar 1 then
    click menu item "Show Sidebar" of menu 1 of menu bar item "View" of menu bar 1
  else
    key code 53
  end if
end tell
APPLESCRIPT
  sleep 0.7
}
hide_sidebar() {
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "View" of menu bar 1
  delay 0.3
  if exists menu item "Hide Sidebar" of menu 1 of menu bar item "View" of menu bar 1 then
    click menu item "Hide Sidebar" of menu 1 of menu bar item "View" of menu bar 1
  else
    key code 53
  end if
end tell
APPLESCRIPT
  sleep 0.7
}
library_open() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $4=="All Boards"' | grep -q .
}
sub_open() {
  # Open a context submenu by OCR-matching its label and hovering the row.
  # Freeform context menus are layer-101 windows without AX items, so this is
  # the only reliable way to target a submenu by name.
  local base="$1" sub="$2"
  # File slugs use underscores ("Move_to"), menu labels use spaces ("Move to").
  local want="${sub//_/ }"
  local geom
  geom=$("$TOOLS/winlist" --menus Freeform 2>/dev/null | head -1)
  [ -z "$geom" ] && { echo "SUBGEOM none for $sub"; return; }
  IFS=, read -r rx ry rw rh <<< "$geom"
  # ff_context_capture crops exactly the layer-101 bounds (no padding).
  local ow=$rw oh=$rh
  local ocr="$META/ocr_$(basename "$base").txt"
  "$TOOLS/menutext" "${base}.png" 0 0 "$ow" "$oh" > "$ocr" 2>/dev/null
  local hit
  hit=$(awk -F'\t' -v want="$want" '
    { t=$3; gsub(/^[^A-Za-z0-9]+/, "", t); gsub(/[^A-Za-z0-9]+$/, "", t) }
    tolower(t)==tolower(want) { print; found=1; exit }
    !pre && index(tolower(t), tolower(want))==1 { pre=$0 }
    !inc && index(tolower(t), tolower(want))>0 { inc=$0 }
    END { if (!found) { if (pre) print pre; else if (inc) print inc } }
  ' "$ocr")
  if [ -z "$hit" ]; then
    echo "SUBROW none for $sub"
    sed 's/^/OCR /' "$ocr" >> "$META/ctx_sub.log"
    return
  fi
  local hx hy
  hx=$(printf '%s' "$hit" | cut -f1)
  hy=$(printf '%s' "$hit" | cut -f2)
  hx=$((rx + hx)); hy=$((ry + hy))
  local dy rect2 x2 y2 w2 h2 slug
  for dy in 0 -6 6 -12 12 -18 18; do
    "$TOOLS/uiclick" move "$hx" "$((hy + dy))" >/dev/null 2>&1
    sleep 1.3
    rect2=$("$TOOLS/winlist" --menus Freeform 2>/dev/null | head -1)
    [ -z "$rect2" ] && continue
    IFS=, read -r x2 y2 w2 h2 <<< "$rect2"
    if [ "$w2" -gt $((rw + 20)) ] || [ $((w2 * h2)) -gt $((rw * rh + 4000)) ]; then
      slug=$(printf '%s' "$sub" | tr ' ,/' '___')
      screencapture -x "${base}__${slug}_full.png"
      screencapture -x -R"$((x2 - 8)),$((y2 - 8)),$((w2 + 16)),$((h2 + 16))" "${base}__${slug}.png"
      echo "SUBOK $sub dy=$dy"
      return
    fi
  done
  echo "SUBNOSUB $sub"
}
ctx() {
  local area="$1" name="$2" sub="${3:-}" idx="${4:-0}"
  local dir="$OUT/$area/$THEME_DIR"
  mkdir -p "$dir"
  osascript "$ROOT/ff_context_capture.applescript" "$dir/$name" "$TOOLS" "" "$SW" "$SH" > "$META/ctx_${name}.txt" 2>&1
  echo "CTX $area/$name :: $(tail -1 "$META/ctx_${name}.txt" 2>/dev/null)"
  if [ -n "$sub" ]; then
    sub_open "$dir/$name" "$sub"
  fi
}
card_geom() {
  # Onboarding cards are 480 pt wide, standalone layer-0 windows.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=400 && a[3]<=600 && a[4]>=450) {print $5; exit}}'
}
close_card() {
  local g x y w h
  g=$(card_geom)
  [ -z "$g" ] && { esc; sleep 0.4; return; }
  # AX Continue works when the card exposes its button; otherwise click the
  # two button positions used by the Welcome (centred) and What's New (right) cards.
  osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of front window
  on error
    try
      click button "Continue" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
  sleep 1.0
  g=$(card_geom)
  if [ -n "$g" ]; then
    IFS=, read -r x y w h <<< "$g"
    click $((x + w - 85)) $((y + h - 25)); sleep 1.0
    g=$(card_geom)
  fi
  if [ -n "$g" ]; then
    IFS=, read -r x y w h <<< "$g"
    click $((x + w / 2)) $((y + h - 25)); sleep 1.0
  fi
  esc; sleep 0.4
}
dismiss_onboarding() {
  # Welcome and What's New can appear several seconds apart. Keep checking
  # for a card and only stop after a 3 s gap with none on screen.
  local i g x y w h
  for i in 1 2 3 4 5 6 7 8; do
    osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of front window
  on error
    try
      click button "Continue" of sheet 1 of front window
    end try
  end try
end tell
APPLESCRIPT
    sleep 1.0
    g=$(card_geom)
    if [ -n "$g" ]; then
      IFS=, read -r x y w h <<< "$g"
      click $((x + w - 85)) $((y + h - 25)); sleep 1.0
      g=$(card_geom)
      if [ -n "$g" ]; then
        IFS=, read -r x y w h <<< "$g"
        click $((x + w / 2)) $((y + h - 25)); sleep 1.0
      fi
    fi
    sleep 3.0
    g=$(card_geom)
    [ -z "$g" ] && break
  done
}

dismiss_icloud() {
  # On a fresh profile an "Enable iCloud Syncing?" prompt can appear after
  # onboarding. Click its AX "Not Now" button; if the sheet is not exposed,
  # find its 260x188 window and click the lower button. Do not use a fixed
  # coordinate: the prompt moves, and the upper button opens System Settings.
  local i g x y w h
  for i in 1 2 3; do
    osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Not Now" of front window
  on error
    try
      click button "Not Now" of sheet 1 of front window
    on error
      try
        click button 2 of sheet 1 of front window
      end try
    end try
  end try
end tell
APPLESCRIPT
    sleep 1.0
    g=$("$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=240 && a[3]<=300 && a[4]>=160 && a[4]<=220) {print $5; exit}}')
    if [ -n "$g" ]; then
      IFS=, read -r x y w h <<< "$g"
      click $((x + w / 2)) $((y + h - 25))
      sleep 1.0
    fi
  done
}
insert_text() {
  menu_click Insert "Text Box"; sleep 0.6
  osascript -e 'tell application "System Events" to keystroke "Freeform text"' >/dev/null 2>&1
  sleep 0.4
  esc; sleep 0.3
}
insert_shape() {
  menu_sub Insert Shape "Rectangle"; sleep 1.0
}
insert_sticky() {
  menu_click Insert "Sticky Note"; sleep 1.0
}
insert_table() {
  menu_click Insert "Table"; sleep 1.2
}
insert_image() {
  menu_click Insert "Choose File"; sleep 2.2
  osascript -e 'tell application "System Events" to keystroke "g" using {command down, shift down}' >/dev/null 2>&1
  sleep 0.7
  osascript -e 'tell application "System Events" to keystroke "/tmp/ff_sample.png"' >/dev/null 2>&1
  sleep 0.5
  osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
  sleep 1.0
  osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
  sleep 1.5
}
make_sample_image() {
  # A clean gradient sample (no UI screenshot) for image states.
  python3 - <<'PY'
import struct, zlib
w, h = 520, 360
rows = []
for y in range(h):
    row = bytearray([0])
    for x in range(w):
        t = (x / (w - 1) + y / (h - 1)) / 2
        r = int(58 + 120 * t)
        g = int(96 + 90 * (1 - t))
        b = int(200 + 55 * t)
        dx, dy = x - w * 0.68, y - h * 0.34
        d = (dx * dx + dy * dy) ** 0.5
        if d < 78:
            a = 0.85 * (1 - d / 78)
            r = int(r * (1 - a) + 255 * a)
            g = int(g * (1 - a) + 255 * a)
            b = int(b * (1 - a) + 255 * a)
        row += bytes((r, g, b))
    rows.append(bytes(row))
raw = b"".join(rows)
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(raw, 9))
       + chunk(b"IEND", b""))
open("/tmp/ff_sample.png", "wb").write(png)
PY
}

# ---------------------------------------------------------------- prepare
echo "=== PREPARE ==="
open -a Freeform
sleep 5
# The Welcome card fills the screen and its Continue button sits near the
# bottom edge; SH-95 (the old guess) lands above the button and does nothing.
click $((SW/2)) $((SH-52)); sleep 2.5
dismiss_onboarding
dismiss_icloud
click 700 300; sleep 0.8
click $((SW/2)) 443; sleep 1.4
esc2
# dismiss premium-content banner if present
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "OK" of front window
  end try
end tell
APPLESCRIPT
sleep 0.5
close_card
normalize_window
# A delayed What's New card can still appear after the first dismissal.
dismiss_onboarding
dismiss_icloud
# Stable board title, set after the delayed prompts: an iCloud sheet that
# appears mid-edit would swallow the keystrokes and leave "Untitled".
show_sidebar
click 330 57; sleep 0.6
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
# What's New can still arrive tens of seconds after launch. Wait out its
# timer and re-check before the first state is captured.
sleep 15
dismiss_onboarding
dismiss_icloud
# Retry the title in case a late onboarding card swallowed the first edit.
show_sidebar
click 700 300; sleep 0.4
click 330 57; sleep 1.0
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "Freeform Demo"' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
sleep 1.0
# sample image for the image states
make_sample_image
shot 03_Windows Board_Empty win
echo "PREPARE DONE"

# ---------------------------------------------------------------- board states
echo "=== BOARD STATES ==="
show_sidebar
hide_sidebar
shot 03_Windows Board_Sidebar_Hidden win
show_sidebar
shot 03_Windows Board_Sidebar_Shown win

menu_click View "Hide Grid"; sleep 0.8
shot 03_Windows Board_Grid_Off win
menu_click View "Show Grid"; sleep 0.8
shot 03_Windows Board_Grid_On win

menu_click View "Show Connectors"; sleep 0.8
shot 03_Windows Board_Connectors_On win
menu_click View "Hide Connectors"; sleep 0.8

osascript -e 'tell application "System Events" to keystroke "-" using command down' >/dev/null 2>&1
sleep 0.7
osascript -e 'tell application "System Events" to keystroke "-" using command down' >/dev/null 2>&1
sleep 0.7
shot 03_Windows Board_Zoom_Out win
osascript -e 'tell application "System Events" to keystroke "0" using command down' >/dev/null 2>&1
sleep 0.8

click 330 57; sleep 0.6
shot 03_Windows Board_Rename_Field win
esc; sleep 0.4

# tab bar (second tab is closed again before the object states)
menu_click View "Show Tab Bar"; sleep 1.0
shot 03_Windows Board_TabBar win
osascript -e 'tell application "System Events" to keystroke "t" using command down' >/dev/null 2>&1
sleep 1.4
shot 03_Windows Board_Tabs_Two win
right 600 97; sleep 0.9
ctx 02_Context Board_Tab_Context
esc2
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.4
show_sidebar
normalize_window

# full screen
menu_click View "Enter Full Screen"; sleep 2.5
shot 03_Windows Board_FullScreen none
osascript -e 'tell application "System Events" to keystroke "f" using {command down, control down}' >/dev/null 2>&1
sleep 2.2
normalize_window
show_sidebar
shot 03_Windows Board_Windowed win

# share (borderless Freeform window, not a sheet)
click 948 57; sleep 2.2
shot 04_Dialogs Board_Share_iCloud dialog
esc; sleep 1.2

# export / print
menu_click File "Export Board as PDF…"; sleep 2.6
shot 04_Dialogs Board_Export_PDF dialog
esc; sleep 1.4
menu_click File "Print Board…"; sleep 3.0
shot 04_Dialogs Board_Print dialog
esc; sleep 1.6
esc; sleep 0.4

# insert dialogs
menu_click Insert "Generate Image"; sleep 2.2
shot 04_Dialogs Insert_Generate_Image dialog
esc; sleep 1.2
menu_click Insert "Link"; sleep 1.6
shot 04_Dialogs Insert_Link dialog
esc; sleep 1.2
menu_click Insert "Choose File"; sleep 2.8
shot 04_Dialogs Insert_Choose_File dialog
esc; sleep 1.4
esc

# object states and context menus
echo "=== OBJECTS ==="
insert_sticky
esc; sleep 0.4
select_object 620 380
shot 03_Windows Board_Sticky_Selected win
right 620 380; sleep 0.9
ctx 02_Context Sticky_Note
esc2
cleanup_objects

insert_shape
shot 03_Windows Board_Shape_Selected win
right 620 380; sleep 0.9
ctx 02_Context Shape "Change Shape"
esc2
cleanup_objects

insert_text
esc; sleep 0.4
select_object 620 382
shot 03_Windows Board_Text_Selected win
right 620 382; sleep 0.9
ctx 02_Context Text_Box
esc2
dbl 620 382; sleep 0.8
right 620 382; sleep 0.9
ctx 02_Context Text_Editing AutoFill
esc2
cleanup_objects

insert_table
shot 03_Windows Board_Table_Selected win
right 620 380; sleep 0.9
ctx 02_Context Table
esc2
dbl 620 380; sleep 0.8
right 620 380; sleep 0.9
ctx 02_Context Table_Cell
esc2
cleanup_objects

insert_image
shot 03_Windows Board_Image_Selected win
right 620 380; sleep 0.9
ctx 02_Context Image "Resize to Fit Content"
esc2
cleanup_objects

# canvas menu
right 850 560; sleep 0.9
ctx 02_Context Canvas_Empty
esc2

# sidebar context (may be absent; recorded honestly)
right 100 120; sleep 0.9
ctx 02_Context Board_Sidebar
esc2

# composite board
echo "=== COMPOSITE BOARD ==="
insert_sticky
esc; sleep 0.5
drag 620 380 330 250
sleep 0.4
insert_shape
esc; sleep 0.5
drag 620 380 480 250
sleep 0.4
insert_image
esc; sleep 0.5
drag 620 380 650 450
esc
shot 03_Windows Board_With_Objects win
cleanup_objects

# scenes
echo "=== SCENES ==="
click 700 300; sleep 0.4
menu_sub View Scenes "Add Scene"; sleep 1.0
wait_small_geom >/dev/null
shot 04_Dialogs Board_Empty_Scene dialog
click_button "Add Scene"; sleep 1.8
shot 03_Windows Board_Scene_Added win
click 460 673; sleep 1.4
shot 03_Windows Board_Scene_Navigator win
click 460 673; sleep 0.8
esc2

# scene export/print (a scene now exists)
menu_click File "Export Scenes as PDF…"; sleep 2.6
shot 04_Dialogs Board_Export_Scenes_PDF dialog
esc; sleep 1.4
menu_click File "Print Scenes…"; sleep 3.0
shot 04_Dialogs Board_Print_Scenes dialog
esc; sleep 1.6
esc; sleep 0.4

# panels
echo "=== PANELS ==="
menu_click Format "Show Colors"; sleep 1.8
shot 04_Dialogs Panel_Colors dialog
for x in 39 81 123 165 207; do
  click $x 296; sleep 0.9
  shot 04_Dialogs "Panel_Colors_Tab_${x}" dialog
done
close_panel "Colors"; sleep 0.8
menu_sub Format Font "Show Fonts"; sleep 2.0
shot 04_Dialogs Panel_Fonts dialog
close_panel "Fonts"; sleep 0.8
esc2

# content hub (menu item is stable; the toolbar icon moves with the sidebar)
echo "=== CONTENT HUB ==="
menu_click View "Show Content Hub"; sleep 3.0
shot 03_Windows Window_ContentHub dialog
for x in 406 499 539 579 619; do
  click $x 106; sleep 1.4
  shot 03_Windows "Window_ContentHub_Tab_${x}" dialog
done
hub_open() {
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2>=1 && $2<100 {split($5,a,","); if (a[3]>=700 && a[4]>=600) {print $1; exit}}'
}
for attempt in 1 2 3; do
  [ -z "$(hub_open)" ] && break
  osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
  sleep 1.3
  [ -n "$(hub_open)" ] && esc
  sleep 0.8
done
dismiss_banner
shot 03_Windows Board_After_ContentHub win
esc2

# new board
echo "=== NEW BOARD ==="
click 981 57; sleep 2.0
shot 03_Windows Board_New_Board win
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.6
show_sidebar
shot 03_Windows Board_Returned win

# ---------------------------------------------------------------- library
echo "=== LIBRARY ==="
show_sidebar
click 278 57; sleep 2.2
if ! library_open; then
  click 278 57; sleep 1.8
fi
if ! library_open; then
  menu_click View "Show Sidebar"; sleep 0.8
  click 278 57; sleep 1.8
fi
shot 03_Windows Library_All_Boards_Grid win
click 651 57; sleep 1.2
shot 03_Windows Library_All_Boards_List win
click 611 57; sleep 1.2
shot 03_Windows Library_All_Boards_Grid_Alt win
for pair in "154 Library_Recents" "190 Library_Shared" "226 Library_Favorites"; do
  set -- $pair
  click 100 "$1"; sleep 1.2
  shot 03_Windows "$2" win
done
click 100 116; sleep 1.0
# search
click 764 57; sleep 0.5
osascript -e 'tell application "System Events" to keystroke "Freeform"' >/dev/null 2>&1
sleep 1.2
shot 03_Windows Library_Search_Results win
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to keystroke "zzzzzz"' >/dev/null 2>&1
sleep 1.2
shot 03_Windows Library_Search_Empty win
osascript -e 'tell application "System Events" to keystroke "a" using command down' >/dev/null 2>&1
osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
sleep 0.6
esc; sleep 0.6
# new folder (toolbar button in the library; File > New Folder is disabled here)
click 184 57; sleep 1.6
shot 04_Dialogs Library_NewFolder_Dialog dialog
click_button "Cancel"; sleep 0.8
esc; sleep 0.6
# card context + Move to submenu (right-click the card title area)
right 380 340; sleep 1.0
ctx 02_Context Library_Card Move_to
esc2
# tab bar in library
osascript -e 'tell application "System Events" to keystroke "t" using command down' >/dev/null 2>&1
sleep 1.6
shot 03_Windows Library_Tabs win
right 800 97; sleep 0.9
ctx 02_Context Library_Tab_Context
esc2
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.2
# sidebar row context (record if present)
right 100 120; sleep 0.9
ctx 02_Context Library_Sidebar
esc2
# back to board (double-click the card title area)
dbl 380 340; sleep 2.2
if library_open; then
  osascript -e 'tell application "System Events" to keystroke "o" using command down' >/dev/null 2>&1
  sleep 1.8
fi
if library_open; then
  click 380 340; sleep 0.4
  osascript -e 'tell application "System Events" to key code 36' >/dev/null 2>&1
  sleep 1.8
fi
normalize_window
show_sidebar
shot 03_Windows Board_After_Library win
echo "=== STATIC BODY DONE ==="

# ---------------------------------------------------------------- menus
echo "=== MENUS CLEAN BOARD ==="
cleanup_objects
click 700 300; sleep 0.5
MB="$OUT/01_MenuBar/$THEME_DIR"
mkdir -p "$MB"
for m in Apple Freeform File Edit Insert Format Arrange View Window Help; do
  echo "--- menu $m ---"
  osascript "$ROOT/ff_menu_capture.applescript" "$m" "$MB/$m" normal noesc "$SW" "$SH" > "$META/menu_${m}.txt" 2>&1
  echo "menu $m normal: $(grep -c '^  ITEM' "$META/menu_${m}.txt" 2>/dev/null) items"
  osascript "$ROOT/ff_menu_capture.applescript" "$m" "$MB/${m}_Option" option noesc "$SW" "$SH" > "$META/menu_${m}_option.txt" 2>&1
  echo "menu $m option: $(grep -c '^  ITEM' "$META/menu_${m}_option.txt" 2>/dev/null) items"
done

# object-specific menu bar states
echo "=== MENUS OBJECT SELECTED ==="
insert_shape
osascript "$ROOT/ff_menu_capture.applescript" Format "$MB/Format_Shape_Selected" normal keep "$SW" "$SH" > "$META/menu_format_shape.txt" 2>&1
osascript "$ROOT/ff_menu_capture.applescript" Arrange "$MB/Arrange_Shape_Selected" normal keep "$SW" "$SH" > "$META/menu_arrange_shape.txt" 2>&1
esc2
cleanup_objects

insert_text
dbl 620 382; sleep 0.6
osascript "$ROOT/ff_menu_capture.applescript" Format "$MB/Format_Text_Editing" normal keep "$SW" "$SH" > "$META/menu_format_text.txt" 2>&1
esc2
cleanup_objects

insert_table
osascript "$ROOT/ff_menu_capture.applescript" Format "$MB/Format_Table_Selected" normal keep "$SW" "$SH" > "$META/menu_format_table.txt" 2>&1
esc2
cleanup_objects

insert_image
osascript "$ROOT/ff_menu_capture.applescript" Format "$MB/Format_Image_Selected" normal keep "$SW" "$SH" > "$META/menu_format_image.txt" 2>&1
esc2
cleanup_objects

# about / privacy / welcome / what's new (last: What's New can block the board)
echo "=== APP DIALOGS ==="
app_menu "About Freeform"; sleep 1.4
shot 04_Dialogs About_Freeform dialog
esc; sleep 1.0
app_menu "Privacy & Analytics"; sleep 2.2
shot 04_Dialogs Privacy_Analytics dialog
close_card
menu_click Help "Welcome to Freeform"; sleep 2.2
shot 04_Dialogs Welcome_to_Freeform dialog
close_card
menu_click Help "What’s New in Freeform"; sleep 2.2
shot 04_Dialogs Whats_New dialog
close_card
esc2

# drawing tools (last: Freeform keeps the drawing toolbar open, so capturing
# these before the other states would leave the toolbar in every later shot)
menu_click Insert "Drawing"; sleep 1.2
shot 03_Windows Board_Drawing_Tools win
drag 430 300 650 470; sleep 0.8
shot 03_Windows Board_Drawing_Stroke win
osascript -e 'tell application "System Events" to keystroke "z" using command down' >/dev/null 2>&1
sleep 0.6
osascript -e 'tell application "System Events" to key code 51' >/dev/null 2>&1
sleep 0.4
esc; sleep 0.5

echo "=== STATIC DONE $(date -u) ==="
find "$OUT" -type f | sed "s|$OUT/||" | sort > "$META/files.txt"
wc -l "$META/files.txt"
