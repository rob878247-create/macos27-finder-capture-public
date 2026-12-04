-- Capture one Freeform menu bar menu (and its submenus) plus a log of its items.
-- Usage: osascript ff_menu_capture.applescript <menuName> <outBase> [option|normal] [keep|noesc] [screenW] [screenH]
-- Outputs <outBase>.png (menu crop), <outBase>_full.png (whole screen),
-- <outBase>__Sub.png, <outBase>__Sub_full.png, and nested variants.
on run argv
	set menuName to item 1 of argv
	set outBase to item 2 of argv
	set optFlag to false
	if (count of argv) > 2 and (item 3 of argv) is "option" then set optFlag to true
	set keepSelection to false
	if (count of argv) > 3 and (item 4 of argv) is "keep" then set keepSelection to true
	set sw to 1024
	set sh to 768
	if (count of argv) > 4 then set sw to (item 5 of argv) as integer
	if (count of argv) > 5 then set sh to (item 6 of argv) as integer
	set logLines to {}
	with timeout of 240 seconds
		tell application "System Events"
			tell process "Freeform"
				set frontmost to true
				delay 0.4
				if not keepSelection then
					key code 53
					delay 0.35
				end if
				set mbi to missing value
				try
					if menuName is "Apple" then
						set mbi to menu bar item 1 of menu bar 1
					else
						set mbi to menu bar item menuName of menu bar 1
					end if
				end try
				if mbi is missing value then error "menu bar item not found: " & menuName
				click mbi
				delay 0.9
				if optFlag then
					key down option
					delay 0.6
				end if
				set m to menu 1 of mbi
				set p to position of m
				set s to size of m
				my shotXY(outBase & ".png", item 1 of p, item 2 of p, item 1 of s, item 2 of s, 18, sw, sh)
				do shell script "screencapture -x " & quoted form of (outBase & "_full.png")
				set end of logLines to "MENU: " & menuName & " option=" & (optFlag as text)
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
				delay 0.35
				repeat with subName in subs
					set subText to subName as text
					try
						key code 53
						delay 0.2
						click mbi
						delay 0.8
						if optFlag then
							key down option
							delay 0.5
						end if
						click menu item subText of menu 1 of mbi
						delay 1.2
						set sm to menu 1 of menu item subText of menu 1 of mbi
						set p2 to position of sm
						set s2 to size of sm
						set ux1 to my min2(item 1 of p, item 1 of p2)
						set uy1 to my min2(item 2 of p, item 2 of p2)
						set ux2 to my max2((item 1 of p) + (item 1 of s), (item 1 of p2) + (item 1 of s2))
						set uy2 to my max2((item 2 of p) + (item 2 of s), (item 2 of p2) + (item 2 of s2))
						my shotXY(outBase & "__" & my sanitize(subText) & ".png", ux1, uy1, ux2 - ux1, uy2 - uy1, 20, sw, sh)
						do shell script "screencapture -x " & quoted form of (outBase & "__" & my sanitize(subText) & "_full.png")
						set end of logLines to "  SUB: " & subText & " | pos=" & (p2 as text) & " size=" & (s2 as text)
						-- nested submenu (depth 2)
						set nested to {}
						try
							repeat with j from 1 to (count of menu items of sm)
								set mi to menu item j of sm
								set nm2 to ""
								try
									set nm2 to name of mi
								end try
								set hs2 to false
								try
									set hs2 to (exists menu 1 of mi)
								end try
								if nm2 is not "" and hs2 then set end of nested to nm2
							end repeat
						end try
						repeat with nestName in nested
							set nestText to nestName as text
							try
								click menu item nestText of sm
								delay 1.0
								set nm3 to menu 1 of menu item nestText of sm
								set p3 to position of nm3
								set s3 to size of nm3
								set vx1 to my min2(ux1, item 1 of p3)
								set vy1 to my min2(uy1, item 2 of p3)
								set vx2 to my max2(ux2, (item 1 of p3) + (item 1 of s3))
								set vy2 to my max2(uy2, (item 2 of p3) + (item 2 of s3))
								my shotXY(outBase & "__" & my sanitize(subText) & "__" & my sanitize(nestText) & ".png", vx1, vy1, vx2 - vx1, vy2 - vy1, 20, sw, sh)
								do shell script "screencapture -x " & quoted form of (outBase & "__" & my sanitize(subText) & "__" & my sanitize(nestText) & "_full.png")
								set end of logLines to "    NEST: " & nestText & " | pos=" & (p3 as text) & " size=" & (s3 as text)
							on error errMsg
								set end of logLines to "    NESTFAIL: " & nestText & " :: " & errMsg
							end try
							key code 53
							delay 0.2
						end repeat
					on error errMsg
						set end of logLines to "  SUBFAIL: " & subText & " :: " & errMsg
					end try
					if optFlag then key up option
					key code 53
					delay 0.2
					key code 53
					delay 0.3
				end repeat
				key code 53
			end tell
		end tell
	end timeout
	set AppleScript's text item delimiters to linefeed
	return logLines as text
end run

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
