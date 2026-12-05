#!/bin/bash
# Thirteenth Freeform probe: diagnose the OCR helper on this runner.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
TOOLS="${TOOLS:-$REPO}"
OUT="$ROOT/out/probe13"
META="$ROOT/out/_meta_probe13"
mkdir -p "$OUT" "$META"
exec > >(tee -a "$META/probe13.log") 2>&1

echo "=== FREEFORM PROBE13 $(date -u) ==="
sw_vers
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
sleep 1
defaults write com.apple.dock autohide -bool true >/dev/null 2>&1 || true
killall Dock >/dev/null 2>&1
sleep 1

open -a Freeform
sleep 5
screencapture -x "$OUT/full.png"
sips -g pixelWidth -g pixelHeight "$OUT/full.png" 2>&1
ls -l "$TOOLS/menutext" 2>&1
file "$TOOLS/menutext" 2>&1

echo "=== full screen OCR ==="
"$TOOLS/menutext" "$OUT/full.png" 0 0 1024 768; echo "exit=$?"

echo "=== menu bar crop OCR ==="
screencapture -x -R"0,0,1024,40" "$OUT/top.png"
"$TOOLS/menutext" "$OUT/top.png" 0 0 1024 40; echo "exit=$?"

echo "=== upscaled menu bar crop OCR ==="
sips -Z 4096 "$OUT/top.png" --out "$OUT/top4x.png" >/dev/null 2>&1
sips -g pixelWidth -g pixelHeight "$OUT/top4x.png" 2>&1
"$TOOLS/menutext" "$OUT/top4x.png" 0 0 4096 160; echo "exit=$?"

echo "=== welcome screen OCR (if visible) ==="
"$TOOLS/menutext" "$OUT/full.png" 0 0 1024 768 > "$META/ocr_full.txt" 2>&1
wc -l "$META/ocr_full.txt"

echo "=== PROBE13 DONE $(date -u) ==="
