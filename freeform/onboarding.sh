#!/bin/bash
# Shared Freeform onboarding helpers, sourced by the capture scripts and probes.
# Requires: TOOLS, META, click() and esc() to be defined by the caller.

card_geom() {
  # Onboarding cards (What's New, Privacy) are 480 pt wide, standalone
  # layer-0 windows, unlike the board and the full-window Welcome view.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 {split($5,a,","); if (a[3]>=400 && a[3]<=600 && a[4]>=450) {print $5; exit}}'
}

close_card() {
  local g x y w h
  g=$(card_geom)
  [ -z "$g" ] && { esc; sleep 0.4; return; }
  # AX Continue works when the card exposes its button; otherwise click the
  # button near the card's lower-right corner (What's New) and then the
  # centred position used by the privacy card.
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

welcome_geom() {
  # The Welcome takeover is a layer-0 Freeform window with an empty title and
  # roughly 930x729 bounds. The board window is titled and smaller cards are
  # 480x600, so this isolates the full-window onboarding view.
  "$TOOLS/winlist" 2>/dev/null | awk -F'\t' '$3=="Freeform" && $2==0 && $4=="" {split($5,a,","); if (a[3]>=800 && a[4]>=600) {print $5; exit}}'
}

find_cyan_button() {
  # Print "cx cy w h" for the largest saturated-cyan pill on screen.
  screencapture -x "$META/_cyan.png" 2>/dev/null || return 1
  "$TOOLS/findcyan" "$META/_cyan.png" 2>/dev/null | head -1
}

dismiss_welcome() {
  # The Welcome screen's Continue button is white-on-cyan, which Vision OCR
  # does not read reliably, and its position depends on the window frame.
  # Locate it by color instead of guessing a coordinate.
  local i g hit cx cy w h
  # Allow up to 15 s for the takeover to appear after launch.
  for i in $(seq 1 30); do
    [ -n "$(welcome_geom)" ] && break
    sleep 0.5
  done
  for i in $(seq 1 10); do
    g=$(welcome_geom)
    if [ -z "$g" ]; then
      echo "WELCOME dismissed"
      return 0
    fi
    hit=$(find_cyan_button)
    if [ -n "$hit" ]; then
      read -r cx cy w h <<< "$hit"
      if [ "${w:-0}" -ge 200 ]; then
        echo "WELCOME click $cx,$cy ${w}x${h}"
        click "$cx" "$cy"
        sleep 1.6
        continue
      fi
    fi
    sleep 0.8
  done
  g=$(welcome_geom)
  if [ -n "$g" ]; then
    IFS=, read -r cx cy w h <<< "$g"
    echo "WELCOME fallback $((cx + w / 2)),$((cy + h - 56))"
    click $((cx + w / 2)) $((cy + h - 56))
    sleep 1.5
  else
    echo "WELCOME dismissed"
  fi
}

dismiss_onboarding() {
  # What's New can appear several seconds apart. Keep checking for a card and
  # only stop after a 3 s gap with none on screen.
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
