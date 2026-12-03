-- Capture one Finder menu bar menu (and every submenu) plus a log of its items.
-- Usage: osascript menu_capture.applescript <menuName> <outBase> [option]
on run argv
	set menuName to item 1 of argv
	set outBase to item 2 of argv
	set optFlag to false
	if (count of argv) > 2 then
		if (item 3 of argv) is "option" then set optFlag to true
	end if
	set sw to 1024
	set sh to 768
	if (count of argv) > 3 then set sw to (item 4 of argv) as integer
	if (count of argv) > 4 then set sh to (item 5 of argv) as integer
	set logLines to {}
	with timeout of 50 seconds
	tell application "System Events"
		tell process "Finder"
			set frontmost to true
			delay 0.4
			key code 53
			delay 0.4
			set mbi to missing value
			try
				set mbi to menu bar item menuName of menu bar 1
			on error
				if menuName is "Apple" then set mbi to menu bar item 1 of menu bar 1
			end try
			if mbi is missing value then error "menu bar item not found: " & menuName
			click mbi
			delay 1.1
			if optFlag then
				key down option
				delay 0.9
			end if
			set m to menu 1 of mbi
			set p to position of m
			set s to size of m
			my shotRect(outBase & ".png", p, s, 18, sw, sh)
			do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
			set end of logLines to "MENU: " & menuName & " (option=" & (optFlag as text) & ")"
			set end of logLines to "  pos=" & (p as text) & " size=" & (s as text)
			set subs to {}
			set n to count of menu items of m
			repeat with i from 1 to n
				set itm to menu item i of m
				set nm to ""
				try
					set nm to name of itm
				end try
				set en to false
				try
					set en to enabled of itm
				end try
				set hasSub to false
				try
					set hasSub to (exists menu 1 of itm)
				end try
				if nm is not "" then
					set end of logLines to "  ITEM: " & nm & " | enabled=" & (en as text) & " | submenu=" & (hasSub as text)
					if hasSub then set end of subs to nm
				end if
			end repeat
			if optFlag then key up option
			key code 53
			delay 0.4
			repeat with subName in subs
				set subText to subName as text
				try
					click mbi
					delay 1.0
					if optFlag then
						key down option
						delay 0.7
					end if
					click menu item subText of menu 1 of mbi
					delay 1.4
					set sm to menu 1 of menu item subText of menu 1 of mbi
					set p2 to position of sm
					set s2 to size of sm
					set ux1 to my min2(item 1 of p, item 1 of p2)
					set uy1 to my min2(item 2 of p, item 2 of p2)
					set ux2 to my max2((item 1 of p) + (item 1 of s), (item 1 of p2) + (item 1 of s2))
					set uy2 to my max2((item 2 of p) + (item 2 of s), (item 2 of p2) + (item 2 of s2))
					my shotXY(outBase & "__" & my sanitize(subText) & ".png", ux1, uy1, ux2 - ux1, uy2 - uy1, 20, sw, sh)
					set end of logLines to "  SUB: " & subText & " | pos=" & (p2 as text) & " size=" & (s2 as text)
					set subItems to {}
					try
						repeat with j from 1 to (count of menu items of sm)
							set end of subItems to name of menu item j of sm
						end repeat
					end try
					set end of logLines to "    SUBITEMS: " & (subItems as text)
				on error errMsg
					set end of logLines to "  SUBFAIL: " & subText & " :: " & errMsg
				end try
				if optFlag then key up option
				key code 53
				delay 0.2
				key code 53
				delay 0.4
			end repeat
			key code 53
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
	set rw to x2 - x1
	set rh to y2 - y1
	set geom to (x1 as text) & "," & (y1 as text) & "," & (rw as text) & "," & (rh as text)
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

on min2(a, b)
	if a < b then
		return a
	else
		return b
	end if
end min2

on max2(a, b)
	if a > b then
		return a
	else
		return b
	end if
end max2
