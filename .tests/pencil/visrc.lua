-- Started by ../pencil_test.sh. Each case opens a new file, presses the keys
-- and compares the text with what is expected.

require('vis')
package.path = os.getenv('VIS_DIR') .. '/?.lua;' .. package.path
local pencil = require('more.pencil')
local work = os.getenv('WORK')

local words = 'aaaa bbbb cccc dddd eeee'          -- 24 characters
local long = 'one two three four five six seven'  -- 33 characters

-- name, file name, text in the file before, keys, expected text.
-- The line width is 20 in every case.
local cases = {
	{ 'wraps between words', 'a.md', '', 'i' .. words,
		'aaaa bbbb cccc dddd\neeee' },
	{ 'wraps more than once', 'a.md', '', 'i' .. words .. ' ' .. words,
		'aaaa bbbb cccc dddd\neeee aaaa bbbb cccc\ndddd eeee' },
	{ 'exactly 20 characters still fit', 'a.md', '', 'iaaaa bbbb cccc ddddd',
		'aaaa bbbb cccc ddddd' },
	{ 'counts umlauts as one character', 'a.md', '', 'iüüüü öööö ääää ßßßßß',
		'üüüü öööö ääää ßßßßß' },
	{ 'a word that is too long stays whole', 'a.md', '', 'iaaaaaaaaaabbbbbbbbbbcccccccccc dd',
		'aaaaaaaaaabbbbbbbbbbcccccccccc\ndd' },
	{ 'continues list items', 'a.md', '', 'i- ' .. words,
		'- aaaa bbbb cccc\n  dddd eeee' },
	{ 'continues quotes', 'a.md', '', 'i> ' .. words,
		'> aaaa bbbb cccc\n> dddd eeee' },
	{ 'does not start a line with a list marker', 'a.md', '', 'iaaaa bbbb cccc dddd - eeee',
		'aaaa bbbb cccc\ndddd - eeee' },
	{ 'leaves headings alone', 'a.md', '', 'i# ' .. words, '# ' .. words },
	{ 'leaves tables alone', 'a.md', '| x |\n', 'A ' .. words, '| x | ' .. words .. '\n' },
	{ 'leaves code blocks alone', 'a.md', '```\nx\n```\n', 'jA ' .. words,
		'```\nx ' .. words .. '\n```\n' },
	{ 'wraps again after a code block', 'a.md', '```\nx\n```\ny\n', 'jjjA ' .. words,
		'```\nx\n```\ny aaaa bbbb cccc\ndddd eeee\n' },
	{ 'keeps links in one piece', 'a.md', '', 'isee also [a b c](d.pdf) x',
		'see also\n[a b c](d.pdf) x' },
	-- 27 Dec 2026: such a line was never wrapped, it just kept growing
	{ 'wraps a line that is already too long', 'a.md', long .. '\n', 'A eight',
		'one two three four\nfive six seven eight\n' },
	{ 'does not touch other long lines', 'a.md', long .. '\nx\n', 'jA y',
		long .. '\nx y\n' },
	{ 'works in .txt files', 'a.txt', '', 'i' .. words, 'aaaa bbbb cccc dddd\neeee' },
	{ 'is off in code files', 'a.lua', '', 'i' .. words, words },
	-- the focus script reads these files line by line
	{ 'is off in todo.md', 'todo.md', '', 'i- ' .. words, '- ' .. words },
	{ 'is off in done.md', 'done.md', '', 'i- ' .. words, '- ' .. words },
	{ ':pencil keeps it on', 'a.md', '', ':pencil<Enter>i' .. words, 'aaaa bbbb cccc dddd\neeee' },
	{ ':pencil off', 'a.md', '', ':pencil off<Enter>i' .. words, words },
	{ ':pencil 10 sets the width', 'a.md', '', ':pencil 10<Enter>i' .. words,
		'aaaa bbbb\ncccc dddd\neeee' },
	{ ':pencil switches it on in code files', 'a.lua', '', ':pencil<Enter>i' .. words,
		'aaaa bbbb cccc dddd\neeee' },
	{ 'one undo restores the line', 'a.md', long .. '\n', 'A eight<Escape>u', long .. '\n' },
}

local function write(path, text)
	local f = assert(io.open(path, 'w'))
	f:write(text)
	f:close()
end

local function run(n, case)
	local name, file, before, keys, expected = table.unpack(case)
	local dir = work .. '/' .. n
	os.execute("mkdir -p '" .. dir .. "'")
	write(dir .. '/' .. file, before)
	pencil.width = 20
	vis:command('e! ' .. dir .. '/' .. file)
	vis:feedkeys(keys .. '<Escape>')
	local text = vis.win.file:content(0, vis.win.file.size)
	vis:command('w')
	if text == expected then return 'ok      ' .. name end
	return 'FAILED  ' .. name .. '\n--- expected\n' .. expected .. '\n--- got\n' .. text .. '\n---'
end

vis.events.subscribe(vis.events.START, function()
	local result = {}
	for n, case in ipairs(cases) do
		local ok, line = pcall(run, n, case)
		result[#result + 1] = ok and line or 'FAILED  ' .. case[1] .. ': ' .. tostring(line)
	end
	write(work .. '/result', table.concat(result, '\n') .. '\n')
	write(work .. '/done', '')
	vis:command('qall!')
end)
