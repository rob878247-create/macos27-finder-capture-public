-- Probe where Finder context menus live on macOS 27 and which synthetic
-- right-click method actually opens them.
-- Usage: osascript ctxprobe.applescript <outDir>
on run argv
	set outDir to item 1 of argv
	set res to ""
	set shotN to 0
	tell application "System Events"
		set res to res & "== PROCESSES ==" & linefeed
		try
			set pn to my joinList(name of every process, ", ")
		set res to res & pn & linefeed
		end try
		set res to res & "== CONTROL CENTER ==" & linefeed
		try
			set res to res & "cc bars=" & (count of menu bars of process "ControlCenter") & linefeed
		end try
		try
			set res to res & "cc uielements=" & (count of UI elements of process "ControlCenter") & linefeed
			set ccTree to my dumpKids(process "ControlCenter", "  ", 0, 3)
			set res to res & ccTree & linefeed
		end try
		set res to res & "== FINDER WINDOWS ==" & linefeed
		tell process "Finder"
			set frontmost to true
			delay 0.4
			set res to res & "windows=" & (count of windows) & linefeed
			try
				set res to res & "bounds=" & (position of front window as text) & " " & (size of front window as text) & linefeed
			end try
			try
				set res to res & "menus-of-process=" & (count of menus) & linefeed
			end try
			try
				set res to res & "menus-of-window1=" & (count of menus of front window) & linefeed
			end try
			try
				set res to res & "menus-of-scrollarea=" & (count of menus of scroll area 1 of front window) & linefeed
			end try
		end tell
	end tell

	-- geometry from Finder itself (safe when no menu is open)
	set b to {100, 100, 700, 600}
	try
		tell application "Finder" to set b to bounds of front window
	end try
	set cx to ((item 1 of b) + 300) as integer
	set cy to ((item 2 of b) + 120) as integer

	-- A: CGEvent right click
	try
		do shell script (item 2 of argv) & " right " & cx & " " & cy
	end try
	delay 1.6
	set shotN to shotN + 1
	do shell script "screencapture -x " & quoted form of (outDir & "/A_cgevent_right.png")
	tell application "System Events"
		tell process "Finder"
			set res to res & "== A: CGEvent right ==" & linefeed
			set pm to my probeMenus()
			set res to res & pm & linefeed
			set ft to my dumpKids(it, "  ", 0, 4)
			set res to res & ft & linefeed
		end tell
	end tell
	tell application "System Events" to key code 53
	delay 0.6
	tell application "System Events" to key code 53
	delay 0.6

	-- B: AXShowMenu on the element under the point
	set res to res & "== B: AXShowMenu ==" & linefeed
	tell application "System Events"
		tell process "Finder"
			try
				set el to my elementAt(it, cx, cy, 0)
				if el is missing value then
					set res to res & "no element at point" & linefeed
				else
					set dsc to my safeText(description of el)
					set res to res & "elem role=" & (role of el) & " desc=" & dsc & linefeed
					set actNames to my joinList(name of every action of el, ",")
					set res to res & "actions=" & actNames & linefeed
					perform action "AXShowMenu" of el
					delay 1.6
					set shotN to shotN + 1
					do shell script "screencapture -x " & quoted form of (outDir & "/B_axshowmenu.png")
					set pm to my probeMenus()
					set res to res & pm & linefeed
					set ft to my dumpKids(it, "  ", 0, 4)
					set res to res & ft & linefeed
				end if
			on error e
				set res to res & "B ERR " & e & linefeed
			end try
		end tell
	end tell
	tell application "System Events" to key code 53
	delay 0.6
	tell application "System Events" to key code 53
	delay 0.6

	-- C: control-click through CGEvent
	set res to res & "== C: CGEvent ctrl-click ==" & linefeed
	try
		do shell script (item 2 of argv) & " ctrlclick " & cx & " " & cy
		delay 1.6
		set shotN to shotN + 1
		do shell script "screencapture -x " & quoted form of (outDir & "/C_cgevent_ctrlclick.png")
		tell application "System Events"
			tell process "Finder"
				set pm to my probeMenus()
			set res to res & pm & linefeed
			end tell
		end tell
	on error e
		set res to res & "C ERR " & e & linefeed
	end try
	tell application "System Events" to key code 53
	delay 0.6

	do shell script "printf %s " & quoted form of res & " > " & quoted form of (outDir & "/probe.txt")
	return "done shots=" & shotN
end run

on probeMenus()
	set res to ""
	tell application "System Events"
		tell process "Finder"
			try
				set res to res & "menus=" & (count of menus) & linefeed
				repeat with mi from 1 to (count of menus)
					set m to menu mi
					set res to res & " menu " & mi & " items=" & (count of menu items of m) & linefeed
					set ps to my safeText(position of m)
					set sz to my safeText(size of m)
					set res to res & "  pos=" & ps & " size=" & sz & linefeed
				end repeat
			end try
			try
				set res to res & "win menus=" & (count of menus of front window) & linefeed
			end try
		end tell
	end tell
	return res
end probeMenus

on elementAt(root, px, py, depth)
	if depth > 8 then return missing value
	tell application "System Events"
		try
			set kids to UI elements of root
		on error
			return missing value
		end try
		repeat with k in kids
			try
				set p to position of k
				set s to size of k
				if (item 1 of p) <= px and (item 2 of p) <= py and ((item 1 of p) + (item 1 of s)) >= px and ((item 2 of p) + (item 2 of s)) >= py then
					set deeper to my elementAt(k, px, py, depth + 1)
					if deeper is not missing value then return deeper
					return k
				end if
			end try
		end repeat
	end tell
	return missing value
end elementAt

on dumpKids(root, prefix, depth, maxDepth)
	set res to ""
	if depth > maxDepth then return res
	tell application "System Events"
		try
			set kids to UI elements of root
		on error
			return res
		end try
		repeat with k in kids
			try
				set r to role of k
				set d to ""
				try
					set d to description of k
				end try
				if d is missing value then set d to ""
				set nm to ""
				try
					set nm to name of k
				end try
				if nm is missing value then set nm to ""
				set res to res & prefix & r & " [" & d & "] name=" & nm & linefeed
				set kidText to my dumpKids(k, prefix & "  ", depth + 1, maxDepth)
				set res to res & kidText
			end try
		end repeat
	end tell
	return res
end dumpKids

on safeText(v)
	try
		return v as text
	on error
		return "?"
	end try
end safeText

on joinList(lst, sep)
	set outText to ""
	set n to count of lst
	repeat with i from 1 to n
		if i > 1 then set outText to outText & sep
		set outText to outText & (item i of lst as text)
	end repeat
	return outText
end joinList
