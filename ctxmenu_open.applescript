-- Open a Finder context menu on the window empty area and leave it open.
-- Usage: osascript ctxmenu_open.applescript <uiclickPath> [x] [y]
on run argv
	set exe to item 1 of argv
	set px to 600
	set py to 500
	if (count of argv) > 1 then set px to (item 2 of argv) as integer
	if (count of argv) > 2 then set py to (item 3 of argv) as integer

	tell application "Finder" to activate
	delay 0.5
	tell application "System Events"
		tell process "Finder"
			set frontmost to true
			key code 53
			delay 0.3
			try
				set b to bounds of front window
				set px to ((item 3 of b) - 300) as integer
				set py to ((item 4 of b) - 150) as integer
			end try
		end tell
	end tell
	do shell script quoted form of exe & " right " & px & " " & py
	delay 1.4
	return "menu at " & px & "," & py
end run
