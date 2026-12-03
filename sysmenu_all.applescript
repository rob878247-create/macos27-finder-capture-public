-- Capture every menu bar extra menu of one process (ControlCenter, Spotlight, Siri).
-- Usage: osascript sysmenu_all.applescript <processName> <outDir>
on run argv
	set procName to item 1 of argv
	set outDir to item 2 of argv
	set sw to 1024
	set sh to 768
	if (count of argv) > 2 then set sw to (item 3 of argv) as integer
	if (count of argv) > 3 then set sh to (item 4 of argv) as integer
	set logLines to {}
	with timeout of 45 seconds
	tell application "System Events"
		tell process procName
			set n to count of menu bar items of menu bar 1
			repeat with i from 1 to n
				set mi to menu bar item i of menu bar 1
				set nm to ""
				try
					set nm to name of mi
				end try
				if nm is "" then set nm to "item" & i
				try
					click mi
					delay 1.0
					set m to menu 1 of mi
					set p to position of m
					set s to size of m
					set outBase to outDir & "/" & my sanitize(procName & "_" & nm)
					my shotRect(outBase & ".png", p, s, 18, sw, sh)
					do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
					set end of logLines to "SYS " & procName & " :: " & nm & " pos=" & (p as text) & " size=" & (s as text)
					key code 53
				on error errMsg
					set end of logLines to "SYSFAIL " & procName & " :: " & nm & " :: " & errMsg
					try
						do shell script "screencapture -x " & quoted form of (outDir & "/" & my sanitize(procName & "_" & nm) & "_full.png")
					end try
					try
						key code 53
					end try
				end try
				delay 0.3
			end repeat
		end tell
	end tell
	end timeout
	set AppleScript's text item delimiters to linefeed
	return logLines as text
end run

on shotRect(outPath, p, s, pad, sw, sh)
	return my shotXY(outPath, item 1 of p, item 2 of p, item 1 of s, item 2 of s, pad, sw, sh)
end shotRect

on shotXY(outPath, x, y, w, h, pad, sw, sh)
	set x1 to x - pad
	set y1 to y - pad
	set x2 to x + w + pad
	set y2 to y + h + pad
	if x1 < 0 then set x1 to 0
	if y1 < 0 then set y1 to 0
	if x2 > sw then set x2 to sw
	if y2 > sh then set y2 to sh
	set geom to (x1 as text) & "," & (y1 as text) & "," & ((x2 - x1) as text) & "," & ((y2 - y1) as text)
	set cmd to "screencapture -x -R" & quoted form of geom & " " & quoted form of outPath
	do shell script cmd
end shotXY

on sanitize(t)
	set outText to ""
	repeat with i from 1 to count of characters of t
		set c to character i of t
		if c is in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" then
			set outText to outText & c
		else
			set outText to outText & "_"
		end if
	end repeat
	if outText is "" then set outText to "item"
	return outText
end sanitize
