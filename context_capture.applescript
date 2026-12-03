-- Capture an already-open Finder context menu, optionally opening one submenu first.
-- Usage: osascript context_capture.applescript <outBase> [submenuName]
on run argv
	set outBase to item 1 of argv
	set subName to ""
	if (count of argv) > 1 then set subName to item 2 of argv
	set sw to 1024
	set sh to 768
	if (count of argv) > 2 then set sw to (item 3 of argv) as integer
	if (count of argv) > 3 then set sh to (item 4 of argv) as integer
	set dbg to ""
	with timeout of 45 seconds
	tell application "System Events"
		tell process "Finder"
			delay 0.3
			-- log which menus are open
			try
				set dbg to "menus=" & (name of every menu as text)
			end try
			set m to menu 1
			set p to position of m
			set s to size of m
			if subName is not "" then
				set clicker to ""
				if (count of argv) > 4 then set clicker to item 5 of argv
				set mi to menu item subName of m
				if clicker is not "" then
					set ip to position of mi
					set isz to size of mi
					set cx to ((item 1 of ip) + ((item 1 of isz) / 2)) as integer
					set cy to ((item 2 of ip) + ((item 2 of isz) / 2)) as integer
					do shell script quoted form of clicker & " move " & (cx as text) & " " & (cy as text)
				else
					click mi
				end if
				delay 1.2
				set sm to menu 1 of mi
				set p2 to position of sm
				set s2 to size of sm
				set ux1 to my min2(item 1 of p, item 1 of p2)
				set uy1 to my min2(item 2 of p, item 2 of p2)
				set ux2 to my max2((item 1 of p) + (item 1 of s), (item 1 of p2) + (item 1 of s2))
				set uy2 to my max2((item 2 of p) + (item 2 of s), (item 2 of p2) + (item 2 of s2))
				my shotXY(outBase & ".png", ux1, uy1, ux2 - ux1, uy2 - uy1, 20, sw, sh)
			else
				my shotRect(outBase & ".png", p, s, 20, sw, sh)
			end if
			do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
			key code 53
		end tell
	end tell
	end timeout
	return "ok " & subName & " " & dbg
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
