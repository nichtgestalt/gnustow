-- Quote a string for the shell (single quotes, ' becomes '\'')
local function shell_quote(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Space g r: compile the current file to PDF with konv. konv runs in the
-- background (detached with setsid), so vis stays usable; a notification
-- reports the result: the PDF path, or konv's error output.
local konv_job = [[
out=$("$HOME/.local/bin/konv" "$1" 2>&1)
if [ $? -eq 0 ]; then
    notify-send -a konv "PDF created" "$(printf '%s\n' "$out" | tail -n 1)"
else
    notify-send -a konv -u critical "PDF failed" "$out"
fi
]]

vis:map(vis.modes.NORMAL, ' gr', function()
    local path = vis.win.file.path

    if path then
        -- save first, konv reads the file from disk
        if vis.win.file.modified then vis:command('w') end
        os.execute('setsid -f sh -c ' .. shell_quote(konv_job) .. ' sh ' ..
            shell_quote(path) .. ' </dev/null >/dev/null 2>&1')
        vis:info('Compiling PDF in the background ...')
    else
        vis:info('No file opened')
    end
end, 'Compile current file to PDF (in the background)')

-- Alt+l: move the cursor line to the top of the window (like zt)
vis:map(vis.modes.NORMAL, '<M-l>', '<vis-window-redraw-top>',
    'Move cursor line to the top of the window')
vis:map(vis.modes.INSERT, '<M-l>', '<vis-window-redraw-top>',
    'Move cursor line to the top of the window')

-- Alt+Shift+l: jump to the end of the last line, then move it to the
-- top of the window (like G + zt)
local function last_line_to_top()
	local win = vis.win
	if not win then return end
	local file = win.file
	local pos = file.size
	-- stay on the last line, not behind its trailing newline
	if pos > 0 and file:content(pos - 1, 1) == '\n' then pos = pos - 1 end
	win.selection.pos = pos
	vis:feedkeys('<vis-window-redraw-top>')
end

vis:map(vis.modes.NORMAL, '<M-L>', last_line_to_top,
    'Jump to the last line and move it to the top of the window')
vis:map(vis.modes.INSERT, '<M-L>', last_line_to_top,
    'Jump to the last line and move it to the top of the window')
