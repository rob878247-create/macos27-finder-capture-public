-- Capture an already-open Finder context menu, optionally opening one submenu first.
-- Usage: osascript context_capture.applescript <outBase> [submenuName] [screenW] [screenH]
-- Never clicks with AppleEvents: submenus are opened with arrow keys, so Finder
-- never has to answer an event while its menu tracking loop is active.
on run argv
	set outBase to item 1 of argv
	set subName to ""
	if (count of argv) > 1 then set subName to item 2 of argv
	set sw to 1024
	set sh to 768
	if (count of argv) > 2 then set sw to (item 3 of argv) as integer
	if (count of argv) > 3 then set sh to (item 4 of argv) as integer
	set dbg to ""
	with timeout of 40 seconds
	tell application "System Events"
		tell process "Finder"
			delay 0.3
			set m to menu 1
			set p to position of m
			set s to size of m
			do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
			try
				my shotRect(outBase & ".png", p, s, 20, sw, sh)
			on error e
				set dbg to dbg & " area:" & e
			end try
			if subName is not "" then
				set idx to my itemIndex(m, subName)
				if idx > 0 then
					set cur to my selectedIndex(m)
					set steps to idx - cur
					if steps > 0 then
						repeat with k from 1 to steps
							key code 125
							delay 0.06
						end repeat
					else if steps < 0 then
						repeat with k from 1 to (-steps)
							key code 126
							delay 0.06
						end repeat
					end if
					delay 0.35
					key code 124
					delay 1.1
					do shell script "screencapture -x " & quoted form of (outBase & "_sub_full.png")
					try
						set sm to menu 1 of menu item subName of m
						set p2 to position of sm
						set s2 to size of sm
						set ux1 to my min2(item 1 of p, item 1 of p2)
						set uy1 to my min2(item 2 of p, item 2 of p2)
						set ux2 to my max2((item 1 of p) + (item 1 of s), (item 1 of p2) + (item 1 of s2))
						set uy2 to my max2((item 2 of p) + (item 2 of s), (item 2 of p2) + (item 2 of s2))
						my shotXY(outBase & "__" & my sanitize(subName) & ".png", ux1, uy1, ux2 - ux1, uy2 - uy1, 20, sw, sh)
						set dbg to dbg & " subok=" & (p2 as text)
					on error e
						set dbg to dbg & " sub:" & e
					end try
					key code 53
				else
					set dbg to dbg & " nosub=" & subName
				end if
			end if
			key code 53
			return "ok " & subName & " " & dbg
		end tell
	end tell
	end timeout
end run

-- Number of Down presses needed to land on the wanted item, counting only
-- named items (separators are skipped by keyboard navigation).
on itemIndex(m, wanted)
	set nmList to name of every menu item of m
	set idx to 0
	repeat with i from 1 to count of nmList
		set nm to item i of nmList
		if nm is missing value then set nm to ""
		if nm is wanted then return idx + 1
		if nm is not "" then set idx to idx + 1
	end repeat
	return 0
end itemIndex

on selectedIndex(m)
	try
		repeat with i from 1 to (count of menu items of m)
			try
				if selected of menu item i of m then return i
			end try
		end repeat
	end try
	return 0
end selectedIndex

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
