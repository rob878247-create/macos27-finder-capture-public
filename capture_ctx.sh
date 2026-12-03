#!/bin/bash
# Capture Finder context menus with CGWindowList geometry (AX does not expose
# context menus on macOS 27). Submenus are opened by OCR-guided mouse hover,
# with keyboard navigation as a fallback.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
THEME="${THEME:-light}"
OUT="$ROOT/out/$THEME"
META="$OUT/_meta"
LOG="$META/context.log"
mkdir -p "$OUT/01_MenuBar" "$OUT/02_Context" "$META"
exec > >(tee -a "$LOG") 2>&1

echo "=== CTX START $(date -u) theme=$THEME ==="
sw_vers
if [ "$THEME" = "dark" ]; then
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
fi
sleep 1.5

mkdir -p "$HOME/FinderCaptureDemo/Projects" "$HOME/FinderCaptureDemo/Archive"
printf 'context menu demo\n' > "$HOME/FinderCaptureDemo/Notes.txt"
screencapture -x -R100,100,480,320 "$HOME/FinderCaptureDemo/Sample.png" >>"$LOG" 2>&1

osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
sleep 0.8
open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
sleep 1.8
DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}')
SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
WX=$((SW/10)); WY=$((SH/10)); WW=$((SW*3/5)); WH=$((SH*3/4))
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 1
# List view makes every item addressable as an AXRow with a real position.
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 1
echo "SCREEN ${SW}x${SH} WINDOW ${WX},${WY} ${WW}x${WH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1; }
menu_rect() { "$ROOT/winlist" --menus 2>>"$LOG"; }

rclick() {
  # Context menus sometimes fail to open right after another menu closes;
  # verify that a Finder menu window exists and retry if it does not.
  local x="$1" y="$2" attempt
  for attempt in 1 2 3; do
    esc; sleep 0.35
    "$ROOT/uiclick" right "$x" "$y" >>"$LOG" 2>&1
    sleep 0.9
    [ -n "$(menu_rect)" ] && return 0
    echo "RETRY menu $x,$y attempt=$attempt" >>"$META/context_rects.log"
  done
  echo "NOMENU $x,$y" >>"$META/context_rects.log"
}

shot_ctx() {
  local base="$1" rect
  screencapture -x "${base}_full.png" >>"$LOG" 2>&1
  rect=$(menu_rect)
  LAST_RECT="$rect"
  if [ -z "$rect" ]; then
    echo "NORECT $(basename "$base")" >>"$META/context_rects.log"
    cp "${base}_full.png" "${base}.png"
  else
    echo "RECT $(basename "$base") $rect" >>"$META/context_rects.log"
    IFS=',' read -r rx ry rw rh <<< "$rect"
    screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "${base}.png" >>"$LOG" 2>&1
  fi
}

sub_open() {
  # $1 base, $2 submenu label as printed in the menu (OCR match)
  local base="$1" sub="$2" rect="${LAST_RECT:-}"
  [ -z "$rect" ] && rect=$(menu_rect)
  [ -z "$rect" ] && return
  rect=$(printf '%s' "$rect" | tr -d ' ')
  IFS=',' read -r rx ry rw rh <<< "$rect"
  local ow=$((rw + 16)) oh=$((rh + 16)) ocr="$META/ocr.txt"
  local iw ih
  iw=$(sips -g pixelWidth "${base}.png" 2>/dev/null | awk '/pixelWidth/{print $2}')
  ih=$(sips -g pixelHeight "${base}.png" 2>/dev/null | awk '/pixelHeight/{print $2}')
  if [ "$iw" != "$ow" ] || [ "$ih" != "$oh" ]; then
    echo "BADBASE $(basename "$base") img=${iw}x${ih} want=${ow}x${oh}" >>"$META/context_rects.log"
    return
  fi
  # OCR the padded crop itself with (0,0,w,h): no screen-coordinate ambiguity,
  # the crop is exactly the image the menu rect describes.
  "$ROOT/menutext" "${base}.png" 0 0 "$ow" "$oh" > "$ocr" 2>>"$LOG"
  echo "OCR $(basename "$base") $(wc -l < "$ocr" | tr -d ' ') lines" >>"$META/context_rects.log"
  # Match the label exactly first, then by prefix, then by substring; separators
  # and the coloured tag dots are not text so they can never shift the row.
  local hit hx hy
  hit=$(awk -F'\t' -v want="$sub" '
    { t=$3; gsub(/^[^A-Za-z0-9]+/, "", t); gsub(/[^A-Za-z0-9]+$/, "", t) }
    tolower(t)==tolower(want) { print; found=1; exit }
    !pre && index(tolower(t), tolower(want))==1 { pre=$0 }
    !inc && index(tolower(t), tolower(want))>0 { inc=$0 }
    END { if (!found) { if (pre) print pre; else if (inc) print inc } }
  ' "$ocr")
  if [ -z "$hit" ]; then
    echo "NOROW $(basename "$base") $sub" >>"$META/context_rects.log"
    sed 's/^/OCR /' "$ocr" >>"$META/context_rects.log"
    return
  fi
  hx=$(printf '%s' "$hit" | cut -f1)
  hy=$(printf '%s' "$hit" | cut -f2)
  hx=$((rx - 8 + hx)); hy=$((ry - 8 + hy))
  local x=$hx dy rect2 r2 grew=0
  # Hover the OCR text centre; if the union does not grow (pointer landed on a
  # separator or row edge) nudge up/down until the submenu window appears.
  for dy in 0 -6 6 -12 12 -18 18; do
    "$ROOT/uiclick" move "$x" "$((hy + dy))" >>"$LOG" 2>&1
    sleep 1.5
    rect2=$(menu_rect)
    rect2=$(printf '%s' "${rect2:-}" | tr -d ' ')
    [ -z "$rect2" ] && continue
    IFS=',' read -r x2 y2 w2 h2 <<< "$rect2"
    if [ "$w2" -gt $((rw + 20)) ] || [ $((w2 * h2)) -gt $((rw * rh + 4000)) ]; then
      rect="$rect2"; grew=1
      echo "HOVER $(basename "$base") $sub y=$((hy + dy)) dy=$dy grown" >>"$META/context_rects.log"
      break
    fi
    echo "TRY $(basename "$base") $sub y=$((hy + dy)) dy=$dy no-growth" >>"$META/context_rects.log"
  done
  [ "$grew" = 0 ] && echo "NOSUB $(basename "$base") $sub (hover did not open a window)" >>"$META/context_rects.log"
  IFS=',' read -r rx ry rw rh <<< "$rect"
  local slug
  slug=$(printf '%s' "$sub" | tr ' ,/' '___')
  screencapture -x "$META/subfull_$(basename "$base")_$slug.png" >>"$LOG" 2>&1
  screencapture -x -R"$((rx-8)),$((ry-8)),$((rw+16)),$((rh+16))" "${base}__$slug.png" >>"$LOG" 2>&1
}

ctx() {
  local name="$1" sub="${2:-}"
  local base="$OUT/02_Context/$name"
  sleep 0.8
  if [ -n "$sub" ]; then
    # Park the pointer on the window title bar so the initial hover highlight and
    # any auto-opened submenu do not confuse geometry detection.
    "$ROOT/uiclick" move $((WX+WW/2)) $((WY+12)) >>"$LOG" 2>&1
    sleep 0.4
  fi
  shot_ctx "$base"
  [ -n "$sub" ] && sub_open "$base" "$sub"
  esc
  sleep 0.35
}

click_toolbar() {
  osascript <<APPLESCRIPT >>"$LOG" 2>&1
tell application "System Events"
  tell process "Finder"
    set frontmost to true
    delay 0.2
    try
      click button "$1" of toolbar 1 of front window
    on error
      try
        click menu button "$1" of toolbar 1 of front window
      on error
        try
          click (first button of toolbar 1 of front window whose description is "$1")
        on error
          try
            click (first menu button of toolbar 1 of front window whose description is "$1")
          end try
        end try
      end try
    end try
  end tell
end tell
APPLESCRIPT
}

echo "=== ROWS ==="
ROW1=$(osascript "$ROOT/find_row.applescript" "Archive" log 2>>"$META/rows.log")
ROW2=$(osascript "$ROOT/find_row.applescript" "Projects" log 2>>"$META/rows.log")
ROW3=$(osascript "$ROOT/find_row.applescript" "Notes.txt" log 2>>"$META/rows.log")
echo "ROWS [$ROW1] [$ROW2] [$ROW3]"
row_center() {
  local g="$1" x y w h
  IFS=',' read -r x y w h <<< "$g"
  echo "$((x+w/2)) $((y+h/2))"
}
if [ -n "$ROW1" ]; then read -r R1X R1Y <<< "$(row_center "$ROW1")"; else R1X=$((WX+250)); R1Y=$((WY+85)); fi
if [ -n "$ROW2" ]; then read -r R2X R2Y <<< "$(row_center "$ROW2")"; else R2X=$((WX+250)); R2Y=$((WY+105)); fi
if [ -n "$ROW3" ]; then read -r R3X R3Y <<< "$(row_center "$ROW3")"; else R3X=$((WX+250)); R3Y=$((WY+125)); fi
echo "CLICK folder=$R1X,$R1Y projects=$R2X,$R2Y file=$R3X,$R3Y"

echo "=== DESKTOP ==="
rclick $((SW-260)) $((SH-240)); ctx "Desktop" "Sort By"
rclick $((SW-260)) $((SH-240)); ctx "Desktop_Use_Stacks"

echo "=== WINDOW ==="
rclick $((WX+WW-260)) $((WY+WH-140)); ctx "Window_Empty" "Sort By"
rclick $((WX+WW-260)) $((WY+WH-140)); ctx "Window_View" "View"

echo "=== ROWS ==="
rclick "$R1X" "$R1Y"; ctx "Folder" "Quick Actions"
rclick "$R3X" "$R3Y"; ctx "File" "Open With"
rclick "$R3X" "$R3Y"; ctx "File_Quick_Actions" "Quick Actions"

echo "=== MULTIPLE ==="
"$ROOT/uiclick" click "$R1X" "$R1Y" >>"$LOG" 2>&1
"$ROOT/uiclick" cmdclick "$R2X" "$R2Y" >>"$LOG" 2>&1
rclick "$R2X" "$R2Y"; ctx "Multiple" "Quick Actions"

echo "=== SIDEBAR / HEADER / PATH ==="
rclick $((WX+95)) $((WY+320)); ctx "Sidebar"
rclick $((WX+WW/2)) $((WY+72)); ctx "List_Header"
"$ROOT/uiclick" cmdclick $((WX+WW/2)) $((WY+28)) >>"$LOG" 2>&1; ctx "Titlebar_Path"

echo "=== TRASH ==="
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.2
rclick $((WX+WW-200)) $((WY+WH-150)); ctx "Trash_Window"
rclick $((WX+WW-200)) $((WY+WH-150)); ctx "Trash_Sort_By" "Sort By"
rclick $((WX+WW-200)) $((WY+WH-150)); ctx "Trash_View" "View"
osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1

echo "=== VIEW-SPECIFIC CONTEXTS ==="
open "$HOME/FinderCaptureDemo" >>"$LOG" 2>&1
sleep 1.5
osascript -e "tell application \"Finder\" to set bounds of front window to {$WX, $WY, $((WX+WW)), $((WY+WH))}" >>"$LOG" 2>&1
osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
sleep 0.8
for v in 1 2 3 4; do
  osascript -e "tell application \"System Events\" to keystroke \"$v\" using command down" >>"$LOG" 2>&1
  sleep 1.0
  case $v in
    1) vn="Icon_View";;
    2) vn="List_View";;
    3) vn="Column_View";;
    4) vn="Gallery_View";;
  esac
  rclick $((WX+WW-70)) $((WY+WH-70)); ctx "$vn" "Sort By"
  if [ "$v" = 1 ]; then
    rclick $((WX+WW-70)) $((WY+WH-70)); ctx "Icon_Clean_Up_By" "Clean Up By"
  fi
done
osascript -e 'tell application "System Events" to keystroke "2" using command down' >>"$LOG" 2>&1
sleep 0.6

if [ "$THEME" = "light" ]; then
  echo "=== NO-WINDOW MENUS ==="
  osascript -e 'tell application "Finder" to close every window' >>"$LOG" 2>&1
  sleep 1.2
  for m in File Edit View Window Help; do
    esc; sleep 0.3
    osascript "$ROOT/menu_capture.applescript" "$m" "$OUT/01_MenuBar/NoWindow_$m" normal "$SW" "$SH" >>"$META/menus.txt" 2>&1
    echo "menu NoWindow $m done"
  done

  echo "=== DOCK ==="
  defaults write com.apple.dock autohide -bool false >>"$LOG" 2>&1
  killall Dock >>"$LOG" 2>&1
  sleep 2.5
  osascript -e 'tell application "Finder" to activate' >>"$LOG" 2>&1
  sleep 0.8
  for item in Finder Trash; do
    osascript "$ROOT/dock_menu.applescript" "$OUT/02_Context/Dock_$item" "$item" "$SW" "$SH" >>"$META/dock.log" 2>&1
    sleep 0.5
  done
fi

echo "=== CONTEXT INVENTORY ==="
find "$OUT/02_Context" -type f | sed "s|$OUT/||" | sort > "$META/context_files.txt"
wc -l < "$META/context_files.txt"
echo "=== CTX DONE $(date -u) ==="
