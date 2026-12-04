#!/bin/bash
# Ninth Freeform probe: context menu AX/window structure, Content Hub, What's New.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
OUT="$ROOT/out"
META="$OUT/_meta"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe9.log") 2>&1

echo "=== FREEFORM PROBE9 $(date -u) theme=${THEME:-light} ==="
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
click() { "$REPO/uiclick" click "$1" "$2" >/dev/null 2>&1; }
right() { "$REPO/uiclick" right "$1" "$2" >/dev/null 2>&1; }

menu_click() {
  local menu="$1" item="$2"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.4
  click menu item "$item" of menu 1 of menu bar item "$menu" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.7
}
menu_sub() {
  local menu="$1" sub="$2" item="$3"
  osascript <<APPLESCRIPT >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  click menu bar item "$menu" of menu bar 1
  delay 0.4
  click menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
  delay 0.4
  click menu item "$item" of menu 1 of menu item "$sub" of menu 1 of menu bar item "$menu" of menu bar 1
end tell
APPLESCRIPT
  sleep 0.8
}

dump_ax() {
  osascript <<'APPLESCRIPT' 2>&1
tell application "System Events" to tell process "Freeform"
  set out to "WINDOWS:" & linefeed
  repeat with w in windows
    try
      set out to out & "id=" & (id of w) & " name=[" & (name of w) & "] role=" & (role of w) & " sub=[" & (subrole of w) & "] pos=" & (position of w as text) & " size=" & (size of w as text) & linefeed
      set out to out & "  uie=" & (count of UI elements of w) & linefeed
      repeat with e in UI elements of w
        try
          set out to out & "    " & (role of e) & " desc=[" & (description of e) & "] name=[" & (name of e) & "] pos=" & (position of e as text) & " size=" & (size of e as text) & linefeed
        end try
      end repeat
    end try
  end repeat
  try
    set out to out & "menu1ofprocess=" & (exists menu 1) & linefeed
  on error e
    set out to out & "menu1ofprocess ERR " & e & linefeed
  end try
  return out
end tell
APPLESCRIPT
}

# ---------- prepare ----------
click $((SW/2)) $((SH-95)); sleep 3
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of sheet 1 of front window
  on error
    try
      click button "Continue" of front window
    end try
  end try
end tell
APPLESCRIPT
sleep 2
click 700 300; sleep 0.8
click $((SW/2)) 443; sleep 1.4
esc2
# close any What's New card that is still around
osascript <<'APPLESCRIPT' >/dev/null 2>&1
tell application "System Events" to tell process "Freeform"
  try
    click button "Continue" of sheet 1 of front window
  on error
    try
      click button "Continue" of front window
    end try
  end try
end tell
APPLESCRIPT
sleep 1
esc2
normalize='
tell application "System Events" to tell process "Freeform"
  try
    set position of front window to {12, 31}
    set size of front window to {1000, 677}
  end try
end tell'
osascript -e "$normalize" >/dev/null 2>&1
sleep 0.8
screencapture -x "$OUT/90_clean.full.png"
"$REPO/winlist" > "$META/winlist_90_clean.txt" 2>&1
dump_ax > "$META/ax_90_clean.txt" 2>&1

# ---------- sticky context menu ----------
echo "=== STICKY CONTEXT ==="
menu_click Insert "Sticky Note"
sleep 1.2
esc; sleep 0.4
right 512 384; sleep 1.4
screencapture -x "$OUT/91_sticky_ctx.full.png"
"$REPO/winlist" > "$META/winlist_91_sticky_ctx.txt" 2>&1
"$REPO/winlist" --menus Freeform > "$META/geom_91_sticky_ctx.txt" 2>&1
dump_ax > "$META/ax_91_sticky_ctx.txt" 2>&1
osascript "$ROOT/ff_context_capture.applescript" "$OUT/92_sticky_ctx_crop" "$REPO" "" "$SW" "$SH" > "$META/ctx_92.txt" 2>&1
echo "ctx92: $(tail -1 "$META/ctx_92.txt")"
# keyboard navigation: down three, right
osascript -e 'tell application "System Events" to key code 125' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 125' >/dev/null 2>&1
sleep 0.3
osascript -e 'tell application "System Events" to key code 125' >/dev/null 2>&1
sleep 0.4
osascript -e 'tell application "System Events" to key code 124' >/dev/null 2>&1
sleep 1.2
screencapture -x "$OUT/93_sticky_sub.full.png"
"$REPO/winlist" > "$META/winlist_93_sticky_sub.txt" 2>&1
"$REPO/winlist" --menus Freeform > "$META/geom_93_sticky_sub.txt" 2>&1
esc2
osascript -e 'tell application "System Events" to keystroke "z" using command down' >/dev/null 2>&1
sleep 0.6
esc2

# ---------- content hub ----------
echo "=== CONTENT HUB ==="
click 474 57; sleep 3.0
screencapture -x "$OUT/94_hub.full.png"
"$REPO/winlist" > "$META/winlist_94_hub.txt" 2>&1
dump_ax > "$META/ax_94_hub.txt" 2>&1
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.5
"$REPO/winlist" > "$META/winlist_95_after_hub_w.txt" 2>&1
screencapture -x "$OUT/95_after_hub_w.full.png"

# ---------- what's new ----------
echo "=== WHATS NEW ==="
menu_click Help "What’s New in Freeform"
sleep 2.0
screencapture -x "$OUT/96_whatsnew.full.png"
"$REPO/winlist" > "$META/winlist_96_whatsnew.txt" 2>&1
dump_ax > "$META/ax_96_whatsnew.txt" 2>&1
esc; sleep 1.0
"$REPO/winlist" > "$META/winlist_97_after_esc.txt" 2>&1
screencapture -x "$OUT/97_after_esc.full.png"
osascript -e 'tell application "System Events" to keystroke "w" using command down' >/dev/null 2>&1
sleep 1.0
"$REPO/winlist" > "$META/winlist_98_after_w.txt" 2>&1
screencapture -x "$OUT/98_after_w.full.png"

# ---------- library new folder ----------
echo "=== LIBRARY NEW FOLDER ==="
click 184 57; sleep 2.0
screencapture -x "$OUT/99_library.full.png"
"$REPO/winlist" > "$META/winlist_99_library.txt" 2>&1
menu_click File "New Folder"
sleep 1.5
screencapture -x "$OUT/100_newfolder.full.png"
"$REPO/winlist" > "$META/winlist_100_newfolder.txt" 2>&1
dump_ax > "$META/ax_100_newfolder.txt" 2>&1
esc; sleep 0.6

echo "=== PROBE9 DONE $(date -u) ==="
find "$OUT" -maxdepth 1 -type f | sed "s|$OUT/||" | sort > "$META/files9.txt"
