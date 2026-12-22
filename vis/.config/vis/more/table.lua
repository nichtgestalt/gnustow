-- more/table.lua: align Markdown tables while typing (like vim-table-mode)
--
-- In a Markdown file, typing | on a line that starts with | re-aligns the
-- whole table around the cursor: every column gets the width of its widest
-- cell, the separator row is rebuilt to match. The spaces are written into
-- the file, so the table also looks aligned in any other program.
--
--   ||            on the line below the header row: becomes the separator row
--   :table        align the table under the cursor (e.g. after pasting)
--   :table-auto   switch aligning while typing on/off (on by default)
--
-- Column alignment follows the separator row: :--- left, ---: right,
-- :---: centered. \| and | inside `code` are kept as cell text.
-- Character widths are counted in UTF-8 characters; wide characters such as
-- emoji or CJK take two cells on screen and will look slightly off.

local M = {}

-- Aligning while typing; can be switched off with :table-auto
M.auto = true

-- Files that count as Markdown: by lexer name or by file name
M.syntaxes = { markdown = true }
M.patterns = { '%.md$', '%.markdown$', '%.mkd$' }

-- Number of UTF-8 characters in s (continuation bytes are not counted)
local function width(s)
	return select(2, s:gsub('[^\128-\191]', ''))
end

local function trim(s)
	return s:match('^%s*(.-)%s*$')
end

-- Byte positions of the cell separators in line: every | that is neither
-- escaped with \ nor inside a `code span`.
local function pipe_positions(line)
	local pos = {}
	local i, n = 1, #line
	local code = nil   -- length of the backtick run that opened a code span
	while i <= n do
		local c = line:sub(i, i)
		if c == '\\' and not code then
			i = i + 2
		elseif c == '`' then
			local run = line:match('^`+', i)
			if not code then
				code = #run
			elseif #run == code then
				code = nil
			end
			i = i + #run
		else
			if c == '|' and not code then pos[#pos + 1] = i end
			i = i + 1
		end
	end
	return pos
end

-- Split a table row into its indentation and trimmed cells.
-- Returns nil if the line is not a table row (does not start with |).
function M.split_row(line)
	local indent, rest = line:match('^(%s*)(|.*)$')
	if not indent then return nil end
	local pipes = pipe_positions(rest)
	if #pipes == 0 or pipes[1] ~= 1 then return nil end
	local cells = {}
	for k = 1, #pipes - 1 do
		cells[#cells + 1] = trim(rest:sub(pipes[k] + 1, pipes[k + 1] - 1))
	end
	-- text after the last | is a cell whose closing | is not typed yet
	local tail = trim(rest:sub(pipes[#pipes] + 1))
	if tail ~= '' then cells[#cells + 1] = tail end
	return indent, cells
end

local function is_separator(cells)
	if #cells == 0 then return false end
	for _, c in ipairs(cells) do
		if not c:match('^:?%-+:?$') then return false end
	end
	return true
end

-- Pad s to width w: 'l'eft, 'r'ight or 'c'enter aligned
local function pad(s, w, align)
	local gap = w - width(s)
	if align == 'r' then
		return string.rep(' ', gap) .. s
	elseif align == 'c' then
		local left = math.floor(gap / 2)
		return string.rep(' ', left) .. s .. string.rep(' ', gap - left)
	end
	return s .. string.rep(' ', gap)
end

-- Align a list of table lines; returns the new lines. Rows with fewer cells
-- are filled up with empty cells, except row `open` (the row being typed):
-- an empty cell there would put the cursor in front of padding.
function M.align(lines, open)
	local indent
	local rows, sep = {}, nil
	for i, line in ipairs(lines) do
		local ind, cells = M.split_row(line)
		indent = indent or ind
		rows[i] = cells
		if not sep and i > 1 and is_separator(cells) then sep = i end
	end

	local ncols = 0
	for _, cells in ipairs(rows) do ncols = math.max(ncols, #cells) end

	-- column alignment from the separator row
	local aligns = {}
	for c = 1, ncols do
		local s = sep and rows[sep][c] or ''
		local l, r = s:sub(1, 1) == ':', s:sub(-1) == ':' and #s > 1
		aligns[c] = (l and r) and 'c' or (r and 'r') or 'l'
		if l and not r then aligns[c] = 'L' end   -- explicit :---
	end

	-- column widths; at least 3 so the separator has room for ---
	local widths = {}
	for c = 1, ncols do
		local w = 3
		for i, cells in ipairs(rows) do
			if i ~= sep and cells[c] then w = math.max(w, width(cells[c])) end
		end
		widths[c] = w
	end

	local out = {}
	for i, cells in ipairs(rows) do
		local parts = {}
		local n = (i == open) and #cells or ncols
		for c = 1, n do
			local w, a = widths[c], aligns[c]
			if i == sep then
				local lc = (a == 'L' or a == 'c') and ':' or ''
				local rc = (a == 'r' or a == 'c') and ':' or ''
				parts[c] = lc .. string.rep('-', w - #lc - #rc) .. rc
			else
				parts[c] = pad(cells[c] or '', w, a == 'L' and 'l' or a)
			end
		end
		out[i] = indent .. '| ' .. table.concat(parts, ' | ') .. ' |'
	end
	return out
end

-- Separator row for a header line, e.g. | --- | --- |
local function separator_for(header)
	local indent, cells = M.split_row(header)
	local parts = {}
	for c = 1, math.max(#cells, 1) do parts[c] = '---' end
	return indent .. '| ' .. table.concat(parts, ' | ') .. ' |'
end

local function is_markdown(win)
	if win.syntax and M.syntaxes[win.syntax] then return true end
	local path = win.file.path
	if not path then return false end
	for _, p in ipairs(M.patterns) do
		if path:match(p) then return true end
	end
	return false
end

-- First and last line number of the table that contains line lnum
local function table_bounds(file, lnum)
	local first, last = lnum, lnum
	while first > 1 and M.split_row(file.lines[first - 1]) do
		first = first - 1
	end
	local count = #file.lines
	while last < count and M.split_row(file.lines[last + 1]) do
		last = last + 1
	end
	return first, last
end

-- Byte offset (0-based) of the start of the line that contains pos.
-- line is that line's text. selection.col is not used for this: right
-- after an edit it can disagree with selection:to().
local function line_start(file, pos, line)
	local from = math.max(0, pos - #line)
	local before = file:content(from, pos - from)
	local nl = before:match('.*()\n')
	return nl and from + nl or from
end

-- Align the table around line lnum. If cursor (byte index in that line,
-- 1-based) is given, the cursor goes back into the same cell afterwards,
-- counted by the | before it.
local function align_at(win, lnum, cursor)
	local file = win.file
	local first, last = table_bounds(file, lnum)
	local old = {}
	for i = first, last do old[#old + 1] = file.lines[i] end

	local pipes_before
	if cursor then
		pipes_before = 0
		for _, p in ipairs(pipe_positions(file.lines[lnum])) do
			if p < cursor then pipes_before = pipes_before + 1 end
		end
	end

	local new = M.align(old, cursor and lnum - first + 1)
	for k, text in ipairs(new) do
		if text ~= old[k] then file.lines[first + k - 1] = text end
	end

	if cursor then
		local line = file.lines[lnum]
		local pipes = pipe_positions(line)
		local p = pipes[math.min(math.max(pipes_before, 1), #pipes)]
		local target = p + 1
		-- not the closing |: skip the padding space into the next cell
		if p ~= pipes[#pipes] then target = target + 1 end
		win.selection:to(lnum, width(line:sub(1, target - 1)) + 1)
	end
end

local function on_pipe()
	local win = vis.win
	if not M.auto or not win or #win.selections ~= 1 or not is_markdown(win) then
		vis:insert('|')
		return
	end
	-- Insert the | ourselves: right after vis:insert() the selection still
	-- reports the old column, so the cursor is placed by hand instead.
	local file, sel = win.file, win.selection
	local lnum, pos = sel.line, sel.pos
	local start = line_start(file, pos, file.lines[lnum])
	file:insert(pos, '|')
	sel.pos = pos + 1
	local line = file.lines[lnum]
	local t = trim(line)

	if t == '|' then return end   -- a row is just being started
	if t == '||' then
		-- shortcut for the separator row, only right below a table row
		if lnum > 1 and M.split_row(file.lines[lnum - 1]) then
			file.lines[lnum] = separator_for(file.lines[lnum - 1])
			align_at(win, lnum)
			sel:to(lnum, width(file.lines[lnum]) + 1)
		end
		return
	end
	if not M.split_row(line) then return end
	-- the cursor is right behind the new |
	align_at(win, lnum, pos - start + 2)
end

vis:map(vis.modes.INSERT, '|', on_pipe, 'Insert | and align the Markdown table')

vis:command_register('table', function(argv, force, win, selection)
	local lnum = selection.line
	if not M.split_row(win.file.lines[lnum]) then
		vis:info('No table under the cursor')
		return false
	end
	align_at(win, lnum)
	return true
end, 'Align the Markdown table under the cursor')

vis:command_register('table-auto', function()
	M.auto = not M.auto
	vis:info('Table aligning while typing: ' .. (M.auto and 'on' or 'off'))
	return true
end, 'Switch aligning Markdown tables while typing on/off')

return M
