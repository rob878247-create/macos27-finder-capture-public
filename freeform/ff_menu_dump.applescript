-- Dump all Freeform menus and submenus without taking screenshots.
-- Usage: osascript ff_menu_dump.applescript [processName] [option]
on run argv
	set procName to "Freeform"
	if (count of argv) > 0 then set procName to item 1 of argv
	set optFlag to false
	if (count of argv) > 1 then
		if (item 2 of argv) is "option" then set optFlag to true
	end if
	set acc to {}
	with timeout of 180 seconds
		tell application "System Events"
			tell process procName
				set frontmost to true
				repeat with mn in {"Apple", "Freeform", "File", "Edit", "Insert", "Format", "Arrange", "View", "Window", "Help"}
					set menuName to mn as text
					key code 53
					delay 0.2
					try
						set mbi to missing value
						if menuName is "Apple" then
							set mbi to menu bar item 1 of menu bar 1
						else
							set mbi to menu bar item menuName of menu bar 1
						end if
						if optFlag then
							key down option
							delay 0.3
						end if
						click mbi
						delay 0.5
						set m to menu 1 of mbi
						set end of acc to "== " & menuName & " == option=" & (optFlag as text)
						my dumpMenu(m, "  ", acc, 0)
						if optFlag then key up option
						key code 53
					on error e
						if optFlag then key up option
						set end of acc to "== " & menuName & " == ERR " & e
					end try
					delay 0.2
				end repeat
			end tell
		end tell
	end timeout
	set AppleScript's text item delimiters to linefeed
	return acc as text
end run

on dumpMenu(m, prefix, acc, depth)
	tell application "System Events"
		try
			set n to count of menu items of m
		on error
			return
		end try
		repeat with i from 1 to n
			try
				set itm to menu item i of m
				set nm to name of itm
				if nm is missing value then set nm to "(sep)"
				set en to enabled of itm
				set extra to ""
				if not en then set extra to " [disabled]"
				set end of acc to prefix & i & ". " & nm & extra
				if depth < 3 then
					try
						set sm to menu 1 of itm
						if (count of menu items of sm) > 0 then
							my dumpMenu(sm, prefix & "    ", acc, depth + 1)
						end if
					end try
				end if
			end try
		end repeat
	end tell
end dumpMenu
