-- Find a row in the front Finder window by its accessibility description/name.
-- Prints "x,y,w,h" or nothing.
on run argv
	set wanted to item 1 of argv
	tell application "System Events"
		tell process "Finder"
			set w to front window
			set elems to entire contents of w
			repeat with e in elems
				try
					if role of e is "AXRow" then
						set d to ""
						try
							set d to description of e
						end try
						if d is "" then
							try
								set d to name of e
							end try
						end if
						if d contains wanted then
							set p to position of e
							set s to size of e
							return (item 1 of p) & "," & (item 2 of p) & "," & (item 1 of s) & "," & (item 2 of s)
						end if
					end if
				end try
			end repeat
		end tell
	end tell
	return ""
end run
