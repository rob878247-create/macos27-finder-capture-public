#!/bin/bash
# Eleventh Freeform probe: dismiss Welcome/What's New by OCR-locating the
# "Continue" button instead of guessing fixed coordinates.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
OUT="$ROOT/out/probe11"
META="$ROOT/out/_meta_probe11"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe11.log") 2>&1

echo "=== FREEFORM PROBE11 $(date -u) ==="
sw_vers
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
sleep 1.5
defaults write com.apple.UniversalAccess reduceMotion -bool false >/dev/null 2>&1 || true
defaults write com.apple.screencapture showCursor -bool true >/dev/null 2>&1 || true
defaults write com.apple.dock autohide -bool true >/dev/null 2>&1
defaults write com.apple.dock show-recents -bool false >/dev/null 2>&1
killall Dock >/dev/null 2>&1
sleep 1.5

DB=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' 2>/dev/null)
SW=$(printf '%s' "$DB" | awk -F', *' '{print $3}'); SH=$(printf '%s' "$DB" | awk -F', *' '{print $4}')
[ -z "${SW:-}" ] && SW=1024
[ -z "${SH:-}" ] && SH=768
echo "SCREEN ${SW}x${SH}"

click() { "$TOOLS/uiclick" click "$1" "$2" >/dev/null 2>&1; }
snap() { screencapture -x "$OUT/$1.full.png"; }

open -a Freeform
sleep 5
snap 00_launch

for i in 1 2 3 4 5 6 7 8 9 10; do
  screencapture -x "$OUT/screen_$i.png"
  "$TOOLS/menutext" "$OUT/screen_$i.png" 0 0 "$SW" "$SH" > "$META/ocr_$i.txt" 2>&1 || true
  echo "--- OCR $i ---"
  cat "$META/ocr_$i.txt"
  hit=$(awk -F'\t' 'tolower($3) ~ /continue/ {print $1" "$2; exit}' "$META/ocr_$i.txt")
  if [ -n "$hit" ]; then
    echo "CLICK continue at $hit"
    click $hit
    sleep 1.5
  else
    echo "NO continue text"
    sleep 2.0
  fi
  snap "after_$i"
done

snap 99_final
echo "=== PROBE11 DONE $(date -u) ==="
