-- Dump an app's AX structure: front window tree + full menu tree with submenus.
-- Usage: osascript ff_axdump.applescript <outDir> [maxDepth] [processName]
on run argv
	set outDir to item 1 of argv
	set maxDepth to 6
	if (count of argv) > 1 then set maxDepth to (item 2 of argv) as integer
	set procName to "Freeform"
	if (count of argv) > 2 then set procName to item 3 of argv
	set acc to {}
	tell application "System Events"
		tell process procName
			set frontmost to true
			delay 0.5
			try
				set w to front window
				set end of acc to "== WINDOW =="
				set end of acc to "name=" & (name of w) & " pos=" & ((position of w) as text) & " size=" & ((size of w) as text)
				my walk(w, 0, maxDepth, acc)
			on error e
				set end of acc to "WINDOWERR " & e
			end try
			set end of acc to "== MENUBAR =="
			set nBars to count of menu bar 1
			repeat with bi from 1 to nBars
				set mbName to ""
				try
					set mbName to name of menu bar item bi of menu bar 1
				end try
				if mbName is missing value then set mbName to ""
				set end of acc to "TOP " & bi & " [" & mbName & "]"
				try
					set mi to menu 1 of menu bar item bi of menu bar 1
					my dumpMenu(mi, "  ", acc, 0)
				on error e
					set end of acc to "  MENUERR " & e
				end try
			end repeat
		end tell
	end tell
	set AppleScript's text item delimiters to linefeed
	set txt to acc as text
	do shell script "mkdir -p " & quoted form of outDir
	do shell script "cat > " & quoted form of (outDir & "/axdump.txt") & " <<'AXEOF'" & linefeed & txt & linefeed & "AXEOF"
	return "acc=" & (count of acc)
end run

on dumpMenu(m, prefix, acc, depth)
	tell application "System Events"
		try
			set itemNames to name of every menu item of m
		on error
			return
		end try
		repeat with i from 1 to count of itemNames
			set nm to item i of itemNames
			if nm is missing value then set nm to "(sep)"
			set extra to ""
			try
				set mi to menu item i of m
				set en to enabled of mi
				if not en then set extra to extra & " [disabled]"
				try
					set mk to value of attribute "AXMenuItemMarkChar" of mi
					if mk is not missing value then set extra to extra & " [mark:" & mk & "]"
				end try
				try
					set sc to value of attribute "AXMenuItemCmdChar" of mi
					if sc is not missing value then set extra to extra & " [" & sc & "]"
				end try
			end try
			set end of acc to prefix & i & ". " & nm & extra
			try
				set sub to menu 1 of menu item i of m
				if (count of menu items of sub) > 0 and depth < 4 then
					my dumpMenu(sub, prefix & "    ", acc, depth + 1)
				end if
			end try
		end repeat
	end tell
end dumpMenu

on walk(e, depth, maxDepth, acc)
	tell application "System Events"
		try
			set r to role of e
		on error
			return
		end try
		set nm to ""
		try
			set nm to name of e
		end try
		if nm is missing value then set nm to ""
		set ds to ""
		try
			set ds to description of e
			if ds is missing value then set ds to ""
		end try
		set val to ""
		try
			set val to value of e
			if val is missing value then set val to ""
			set val to val as text
			if (count of characters of val) > 60 then set val to (text 1 thru 60 of val)
		end try
		set posTxt to ""
		try
			set posTxt to ((position of e) as text) & " " & ((size of e) as text)
		end try
		set pad to ""
		repeat with k from 1 to depth
			set pad to pad & "  "
		end repeat
		set end of acc to pad & r & " name=[" & nm & "] desc=[" & ds & "] val=[" & val & "] " & posTxt
		if (count of acc) > 1200 then return
		if depth < maxDepth then
			try
				set kids to UI elements of e
				repeat with c in kids
					my walk(c, depth + 1, maxDepth, acc)
				end repeat
			end try
		end if
	end tell
end walk
