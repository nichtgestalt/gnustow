-- more/autoclose.lua: close brackets and quotes while typing
--
-- The work is done by vis-autoclose (https://codeberg.org/luxanna/vis-autoclose,
-- unchanged copy of commit 743d494 in more/vis-autoclose):
--   (           inserts () with the cursor in between, same for [ { " ' `
--   )           in front of a ) only moves over it
--   Backspace   inside an empty pair deletes both characters
--
-- This file only adds exceptions where a pair would be in the way:
--   * quotes after a letter, e.g. the apostrophe in geht's
--   * a third ` or " in a row, e.g. ``` for a code block
--   * < outside of Markdown, HTML and XML, e.g. cat <file
--   * the command line (:) and the search (/ and ?)
--
-- Load it after more.pencil, so that long lines are wrapped first.

local M = {}

-- Files in which < is closed with >
M.angle_patterns = { '%.md$', '%.html?$', '%.xml$', '%.svg$' }

local quotes = { ["'"] = true, ['"'] = true, ['`'] = true }
local openers = { ['('] = true, ['['] = true, ['{'] = true, ['<'] = true }

-- The command line is a window without a file name; its line starts with the
-- character that opened it
local function in_prompt(win)
	if win.file.path then return false end
	local line = win.file.lines[win.selection.line] or ''
	return line:match('^[:/?]') ~= nil
end

local function closes_angle(win)
	local path = win.file.path or ''
	for _, p in ipairs(M.angle_patterns) do
		if path:match(p) then return true end
	end
	return false
end

-- Should key be typed as it is, without a partner?
local function plain(win, key)
	if in_prompt(win) then return true end
	if key == '<' then return not closes_angle(win) end
	if not quotes[key] then return false end
	local pos = win.selection.pos
	-- in front of the same quote: vis-autoclose moves over it
	if not pos or pos == 0 or win.file:content(pos, 1) == key then return false end
	local before = win.file:content(pos - 1, 1)
	-- \128-\255: part of a letter such as ä or é
	return before == key or before:match('[%w\128-\255]') ~= nil
end

vis.events.subscribe(vis.events.INPUT, function(key)
	if not vis.win or not (quotes[key] or openers[key]) then return end
	-- false: vis inserts the character, handlers after this one are not asked
	if plain(vis.win, key) then return false end
end)

require('more.vis-autoclose')

return M
