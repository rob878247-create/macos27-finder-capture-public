#!/bin/bash
# Capture Finder context menus with CGWindowList geometry (AX does not expose
# context menus on macOS 27). Submenus are opened by OCR-guided mouse hover.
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
echo "SCREEN ${SW}x${SH} WINDOW ${WX},${WY} ${WW}x${WH}"

esc() { osascript -e 'tell application "System Events" to key code 53' >>"$LOG" 2>&1; }
rclick() { esc; sleep 0.25; "$ROOT/uiclick" right "$1" "$2" >>"$LOG" 2>&1; }

shot_ctx() {
  local base="$1"
  screencapture -x "${base}_full.png" >>"$LOG" 2>&1
  local rect
  rect=$("$ROOT/winlist" --menus 2>>"$LOG")
  if [ -z "$rect" ]; then
    echo "NORECT $(basename "$base")" >>"$META/context_rects.log"
    cp "${base}_full.png" "${base}.png"
  else
    echo "RECT $(basename "$base") $rect" >>"$META/context_rects.log"
    screencapture -x -R"$rect" "${base}.png" >>"$LOG" 2>&1
  fi
}

ctx() {
  local name="$1" sub="${2:-}"
  local base="$OUT/02_Context/$name"
  sleep 0.8
  shot_ctx "$base"
  if [ -n "$sub" ]; then
    local rect
    rect=$("$ROOT/winlist" --menus 2>>"$LOG")
    if [ -n "$rect" ]; then
      local hit
      hit=$("$ROOT/menutext" "${base}_full.png" $(printf '%s' "$rect" | tr ',' ' ') 2>>"$LOG" | grep -i -m1 -- "$sub")
      if [ -n "$hit" ]; then
        local hx hy
        hx=$(printf '%s' "$hit" | cut -f1)
        hy=$(printf '%s' "$hit" | cut -f2)
        "$ROOT/uiclick" move "$hx" "$hy" >>"$LOG" 2>&1
        sleep 1.1
        local rect2
        rect2=$("$ROOT/winlist" --menus 2>>"$LOG")
        [ -n "$rect2" ] && rect="$rect2"
        screencapture -x -R"$rect" "${base}__$(printf '%s' "$sub" | tr ' ' '_').png" >>"$LOG" 2>&1
        echo "SUB $name $sub at $hx,$hy" >>"$META/context_rects.log"
      else
        echo "NOSUB $name $sub" >>"$META/context_rects.log"
      fi
    fi
  fi
  esc
  sleep 0.3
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
FBX=$((WX+320)); FB1=$((WY+90)); FB2=$((WY+114)); FB3=$((WY+138))
if [ -n "$ROW1" ]; then read -r R1X R1Y <<< "$(row_center "$ROW1")"; else R1X=$FBX; R1Y=$FB1; fi
if [ -n "$ROW3" ]; then read -r R3X R3Y <<< "$(row_center "$ROW3")"; else R3X=$FBX; R3Y=$FB3; fi
if [ -n "$ROW2" ]; then read -r R2X R2Y <<< "$(row_center "$ROW2")"; else R2X=$FBX; R2Y=$FB2; fi

echo "=== DESKTOP ==="
rclick $((SW-260)) $((SH-240)); ctx "Desktop" "Sort By"
rclick $((SW-260)) $((SH-240)); ctx "Desktop_View" "View"
rclick $((SW-260)) $((SH-240)); ctx "Desktop_Use_Stacks" "Use Stacks"

echo "=== WINDOW ==="
rclick $((WX+WW-260)) $((WY+WH-140)); ctx "Window_Empty" "Sort By"
rclick $((WX+WW-260)) $((WY+WH-140)); ctx "Window_View" "View"
rclick $((WX+WW-260)) $((WY+WH-140)); ctx "Window_Clean_Up_By" "Clean Up By"

echo "=== ROWS ==="
rclick "$R1X" "$R1Y"; ctx "Folder" "Open With"
rclick "$R1X" "$R1Y"; ctx "Folder_Tags" "Tags"
rclick "$R3X" "$R3Y"; ctx "File" "Open With"
rclick "$R3X" "$R3Y"; ctx "File_Share" "Share"
rclick "$R3X" "$R3Y"; ctx "File_Quick_Actions" "Quick Actions"
rclick "$R3X" "$R3Y"; ctx "File_Services" "Services"
rclick "$R3X" "$R3Y"; ctx "File_Tags" "Tags"

echo "=== MULTIPLE ==="
"$ROOT/uiclick" click "$R1X" "$R1Y" >>"$LOG" 2>&1
"$ROOT/uiclick" cmdclick "$R2X" "$R2Y" >>"$LOG" 2>&1
rclick "$R2X" "$R2Y"; ctx "Multiple" "Open With"
rclick "$R2X" "$R2Y"; ctx "Multiple_Tags" "Tags"

echo "=== SIDEBAR / TOOLBAR ==="
rclick $((WX+95)) $((WY+320)); ctx "Sidebar"
click_toolbar "Action"; ctx "Toolbar_Action"
click_toolbar "Share"; ctx "Toolbar_Share"
click_toolbar "Group"; ctx "Toolbar_Group"
click_toolbar "Sort"; ctx "Toolbar_Sort"
rclick $((WX+WW/2)) $((WY+66)); ctx "List_Header" "Sort By"
"$ROOT/uiclick" cmdclick $((WX+40)) $((WY+26)) >>"$LOG" 2>&1; ctx "Titlebar_Path"

echo "=== TRASH ==="
osascript -e 'tell application "Finder" to open trash' >>"$LOG" 2>&1
sleep 1.2
rclick $((WX+WW-200)) $((WY+WH-150)); ctx "Trash_Window"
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
