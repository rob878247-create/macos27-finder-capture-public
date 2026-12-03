-- Find a row in the front Finder window by text inside it.
-- Prints "x,y,w,h" or nothing. Second arg "log" prints diagnostics to stderr.
on run argv
	set wanted to item 1 of argv
	set wantLog to false
	if (count of argv) > 1 then set wantLog to true
	set hits to {}
	tell application "System Events"
		tell process "Finder"
			set w to front window
			my scanRows(w, wanted, hits, 0, wantLog)
		end tell
	end tell
	if (count of hits) is 0 then
		if wantLog then log "no row for " & wanted
		return ""
	end if
	set r to item 1 of hits
	set p to item 1 of r
	set s to item 2 of r
	return ((item 1 of p) as text) & "," & ((item 2 of p) as text) & "," & ((item 1 of s) as text) & "," & ((item 2 of s) as text)
end run

on scanRows(e, wanted, hits, depth, wantLog)
	if (count of hits) > 0 then return
	if depth > 24 then return
	tell application "System Events"
		try
			set r to role of e
		on error
			return
		end try
		if r is "AXRow" then
			set t to my rowText(e, 0)
			if wantLog then log "ROW [" & t & "]"
			if t contains wanted then
				try
					set p to position of e
					set s to size of e
					set end of hits to {p, s}
				end try
				return
			end if
		end if
		try
			set kids to UI elements of e
		on error
			return
		end try
		repeat with c in kids
			my scanRows(c, wanted, hits, depth + 1, wantLog)
			if (count of hits) > 0 then return
		end repeat
	end tell
end scanRows

on rowText(e, depth)
	if depth > 6 then return ""
	set t to ""
	tell application "System Events"
		try
			set v to value of e
			if v is not missing value then set t to t & " " & (v as text)
		end try
		try
			set n to name of e
			if n is not missing value then set t to t & " " & (n as text)
		end try
		try
			set d to description of e
			if d is not missing value then set t to t & " " & (d as text)
		end try
		try
			set kids to UI elements of e
			repeat with c in kids
				set t to t & my rowText(c, depth + 1)
			end repeat
		end try
	end tell
	return t
end rowText
