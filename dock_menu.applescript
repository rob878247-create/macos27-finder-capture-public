-- Capture the Dock context menu of one item (Finder, Trash, ...).
-- Usage: osascript dock_menu.applescript <outBase> <itemName> [screenW] [screenH]
on run argv
	set outBase to item 1 of argv
	set appName to item 2 of argv
	set sw to 1024
	set sh to 768
	if (count of argv) > 2 then set sw to (item 3 of argv) as integer
	if (count of argv) > 3 then set sh to (item 4 of argv) as integer
	with timeout of 30 seconds
	tell application "System Events"
		tell process "Dock"
			set target to missing value
			try
				repeat with e in (UI elements of list 1)
					try
						if (name of e as text) is appName then set target to e
					end try
				end repeat
			end try
			if target is missing value then return "notfound " & appName
			perform action "AXShowMenu" of target
			delay 1.0
			set m to missing value
			try
				set m to menu 1
			on error
				try
					set m to menu 1 of target
				end try
			end try
			if m is missing value then
				do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
				key code 53
				return "nomenu " & appName
			end if
			set p to position of m
			set s to size of m
			my shotRect(outBase & ".png", p, s, 18, sw, sh)
			do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
			key code 53
			return "ok " & appName
		end tell
	end tell
	end timeout
end run

on shotRect(outPath, p, s, pad, sw, sh)
	set x1 to (item 1 of p) - pad
	set y1 to (item 2 of p) - pad
	set x2 to (item 1 of p) + (item 1 of s) + pad
	set y2 to (item 2 of p) + (item 2 of s) + pad
	if x1 < 0 then set x1 to 0
	if y1 < 0 then set y1 to 0
	if x2 > sw then set x2 to sw
	if y2 > sh then set y2 to sh
	set geom to (x1 as text) & "," & (y1 as text) & "," & ((x2 - x1) as text) & "," & ((y2 - y1) as text)
	do shell script "screencapture -x -R" & quoted form of geom & " " & quoted form of outPath
end shotRect
