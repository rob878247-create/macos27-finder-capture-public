-- Capture an already-open Freeform context menu using its layer-101 window.
-- Freeform context menus are app-owned layer-101 windows and are NOT exposed
-- as `menu 1 of process`, so cropping by AX menu geometry fails. `winlist`
-- reports the real window bounds, which is what this script uses.
--
-- Usage: osascript ff_context_capture.applescript <outBase> <toolsDir> [submenuName] [sw] [sh]
-- The optional submenuName is recorded in the log; opening submenus by name is
-- done by the caller with keyboard navigation when needed.

on run argv
	set outBase to item 1 of argv
	set toolsDir to item 2 of argv
	set subName to ""
	if (count of argv) > 2 then set subName to item 3 of argv
	set sw to 1024
	set sh to 768
	if (count of argv) > 3 then set sw to (item 4 of argv) as integer
	if (count of argv) > 4 then set sh to (item 5 of argv) as integer
	set dbg to ""
	with timeout of 60 seconds
		set geom to ""
		repeat with attempt from 1 to 8
			try
				set geom to do shell script quoted form of (toolsDir & "/winlist") & " --menus Freeform"
			on error
				set geom to ""
			end try
			if geom is not "" then exit repeat
			delay 0.35
		end repeat
		if geom is not "" then
			do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
			set AppleScript's text item delimiters to ","
			set parts to text items of geom
			set AppleScript's text item delimiters to ""
			if (count of parts) is 4 then
				set x1 to (item 1 of parts) as integer
				set y1 to (item 2 of parts) as integer
				set rw to (item 3 of parts) as integer
				set rh to (item 4 of parts) as integer
				set x2 to x1 + rw
				set y2 to y1 + rh
				if x1 < 0 then set x1 to 0
				if y1 < 0 then set y1 to 0
				if x2 > sw then set x2 to sw
				if y2 > sh then set y2 to sh
				set g2 to (x1 as text) & "," & (y1 as text) & "," & ((x2 - x1) as text) & "," & ((y2 - y1) as text)
				try
					do shell script "screencapture -x -R" & quoted form of g2 & " " & quoted form of (outBase & ".png")
					set dbg to " geom=" & g2
				on error e
					set dbg to dbg & " crop:" & e
				end try
			else
				set dbg to dbg & " badgeom=" & geom
			end if
		else
			set dbg to dbg & " nomenu"
		end if
		if subName is not "" then set dbg to dbg & " sub=" & subName
		return "ok" & dbg
	end timeout
end run
