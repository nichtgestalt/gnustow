-- more/pencil.lua: hard-wrap lines while typing (like HardPencil / textwidth)
--
-- As soon as a line gets longer than M.width characters, the last word moves
-- to a new line. This writes a real newline into the file, as if Enter had
-- been pressed. Words are never cut; a single word that is longer than the
-- limit stays in one piece.
--
--   :pencil       switch wrapping on for the current window
--   :pencil 72    the same, and set the line width to 72
--   :pencil off   switch wrapping off for the current window
--
-- On by default for the file names in M.patterns (except M.exclude), off
-- everywhere else.
-- Indentation, > quotes and list items are continued on the new line.
-- Not wrapped: headings, table rows, fenced code blocks and [links](...).
-- Typing in a line that is already too long wraps all of it up to the cursor;
-- long lines you do not type in are left alone.

local M = {}

M.width = 115

-- Files that are wrapped automatically
M.patterns = { '%.md$', '%.markdown$', '%.mkd$', '%.txt$' }

-- Exceptions: the focus script reads these line by line, one task per line
M.exclude = { '/todo%.md$', '/done%.md$' }

-- Windows switched on/off by hand with :pencil
local override = {}

-- Number of UTF-8 characters in s (continuation bytes are not counted)
local function width(s)
	return select(2, s:gsub('[^\128-\191]', ''))
end

local function enabled(win)
	if override[win] ~= nil then return override[win] end
	local path = win.file.path
	if not path then return false end
	for _, p in ipairs(M.exclude) do
		if path:match(p) then return false end
	end
	for _, p in ipairs(M.patterns) do
		if path:match(p) then return true end
	end
	return false
end

-- Text of the cursor line in front of pos
local function text_before(file, pos)
	local size = 1024
	while true do
		local from = math.max(0, pos - size)
		local chunk = file:content(from, pos - from) or ''
		local line = chunk:match('\n([^\n]*)$')
		if line then return line end
		if from == 0 then return chunk end
		size = size * 4
	end
end

-- Is the line that starts at byte offset start inside a ``` code block?
local function in_code_block(file, start)
	if start == 0 then return false end
	local fence
	for line in file:content(0, start):gmatch('([^\n]*)\n') do
		local mark = line:match('^%s*(```)') or line:match('^%s*(~~~)')
		if mark and not fence then
			fence = mark
		elseif mark and mark == fence then
			fence = nil
		end
	end
	return fence ~= nil
end

-- Split a line into the length of its prefix (indentation, quote and list
-- markers) and the prefix for the continuation line.
local function prefixes(line)
	local lead = line:match('^[%s>]*')
	local rest = line:sub(#lead + 1)
	local marker = rest:match('^[-+*]%s+') or rest:match('^%d+[.)]%s+') or ''
	return #lead + #marker, lead .. string.rep(' ', #marker)
end

-- Would this text turn into a list item, heading, quote or table row if it
-- stood at the start of a line?
local function is_markup(s)
	return s:match('^[-+*=]+$') or s:match('^[-+*]%s') or s:match('^[#>|]')
		or s:match('^%d+[.)]?$') or s:match('^%d+[.)]%s')
end

-- Does text end inside a [link](target)?
local function in_link(text)
	return text:match('%[[^%]]*$') or text:match('%]%([^)]*$')
end

-- Find the best break in line: the last one that keeps the first part within
-- the limit, otherwise the first possible one. key is the character about to
-- be typed. Returns the first and last byte of the white space there, or nil.
local function find_break(line, key, skip)
	local first, last
	local init = skip + 1
	while true do
		local s, e = line:find('%s+', init)
		if not s then break end
		local head = line:sub(1, s - 1)
		if s > skip + 1 and not in_link(head)
				and not is_markup(line:sub(e + 1) .. key) then
			if first and width(head) > M.width then break end
			first, last = s, e
		end
		init = e + 1
	end
	return first, last
end

-- Wrap before, the text in front of the cursor, so that key still fits.
-- Returns the wrapped text, or nil if there is nothing to do.
function M.wrap(before, key)
	if width(before) + width(key) <= M.width then return nil end
	if before:match('^%s*#+%s') or before:match('^%s*|') then return nil end
	local lines, rest = {}, before
	while width(rest) + width(key) > M.width do
		local skip, prefix = prefixes(rest)
		local first, last = find_break(rest, key, skip)
		if not first then break end
		lines[#lines + 1] = rest:sub(1, first - 1)
		rest = prefix .. rest:sub(last + 1)
	end
	if #lines == 0 then return nil end
	lines[#lines + 1] = rest
	return table.concat(lines, '\n')
end

vis.events.subscribe(vis.events.INPUT, function(key)
	local win = vis.win
	if not win or vis.mode ~= vis.modes.INSERT or key:match('^%s') then return end
	if #win.selections ~= 1 or not enabled(win) then return end

	local file, sel = win.file, win.selection
	local pos = sel.pos
	if not pos then return end
	local before = text_before(file, pos)
	local new = M.wrap(before, key)
	if not new then return end
	local start = pos - #before
	if in_code_block(file, start) then return end

	-- replace only what changes: everything from the first break on
	local same = new:find('\n', 1, true) - 1
	file:delete(start + same, #before - same)
	file:insert(start + same, new:sub(same + 1))
	sel.pos = start + #new
	-- returning nothing lets vis insert the typed character as usual
end)

vis.events.subscribe(vis.events.WIN_CLOSE, function(win)
	override[win] = nil
end)

vis:command_register('pencil', function(argv, force, win)
	if argv[1] == 'off' then
		override[win] = false
	elseif argv[1] then
		local n = tonumber(argv[1])
		if not n or n < 10 or n % 1 ~= 0 then
			vis:info('Usage: :pencil [width|off], width is at least 10')
			return false
		end
		M.width = n
		override[win] = true
	else
		override[win] = true
	end
	vis:info(override[win] and ('Hard wrap: on, width ' .. M.width) or 'Hard wrap: off')
	return true
end, 'Hard-wrap lines while typing: on, off, or set the width')

return M
