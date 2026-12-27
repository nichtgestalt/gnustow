-- Started by ../autoclose_test.sh, see ../vis_cases.lua

require('vis')
local dir = os.getenv('VIS_DIR')
package.path = dir .. '/?.lua;' .. dir .. '/?/init.lua;' .. package.path
-- loaded together, as in the real visrc.lua
require('more.table')
local pencil = require('more.pencil')
require('more.autoclose')
local run_cases = dofile(os.getenv('TESTS') .. '/vis_cases.lua')

-- :echo TEXT writes TEXT into the file, to see what the command line received
vis:command_register('echo', function(argv, force, win)
	win.file:insert(0, table.concat(argv, ' '))
	return true
end, 'Test')

-- name, file name, text in the file before, keys, expected text
local cases = {
	{ 'closes a bracket', 'a.md', '', 'i(', '()' },
	{ 'cursor is in between', 'a.md', '', 'i(abc', '(abc)' },
	{ 'typing the closing one moves over it', 'a.md', '', 'i(abc) x', '(abc) x' },
	{ 'nested brackets', 'a.md', '', 'i([{x', '([{x}])' },
	{ 'double quotes', 'a.md', '', 'i"hallo" x', '"hallo" x' },
	{ 'single quotes', 'a.md', '', "isag 'nein' x", "sag 'nein' x" },
	{ 'inline code', 'a.md', '', 'i`ls` x', '`ls` x' },
	{ 'Markdown link', 'a.md', '', 'i[a b](c.pdf) x', '[a b](c.pdf) x' },
	{ 'not in front of a word', 'a.md', 'abc\n', 'i(', '(abc\n' },
	{ 'two cursors', 'a.md', 'a\nb\n', '<C-j>A(x', 'a(x)\nb(x)\n' },
	{ 'one undo', 'a.md', 'x\n', 'A (ab)<Escape>u', 'x\n' },

	{ 'Backspace deletes an empty pair', 'a.md', '', 'i(<Backspace>x', 'x' },
	{ 'Backspace deletes a letter', 'a.md', '', 'iab<Backspace>c', 'ac' },
	{ 'Backspace deletes an umlaut', 'a.md', '', 'iaü<Backspace>c', 'ac' },
	{ 'Backspace joins lines', 'a.md', 'a\nb\n', 'ji<Backspace>', 'ab\n' },

	{ 'apostrophe', 'a.md', '', "igeht's gut", "geht's gut" },
	{ 'apostrophe after an accent', 'a.md', '', "iColà's x", "Colà's x" },
	{ 'opening a code block', 'a.md', 'x\n', 'O```sh', '```sh\nx\n' },
	{ 'three double quotes', 'a.lua', '', 'i"""x', '"""x' },
	{ '< in Markdown', 'a.md', '', 'i<https://a.b> x', '<https://a.b> x' },
	{ '< in a script', 'a.sh', '', 'i[ $a < $b ] x', '[ $a < $b ] x' },
	{ '<< in a script', 'a.sh', '', 'icat <<E', 'cat <<E' },
	{ 'not in the command line', 'a.md', '', ':echo a(b"c<Enter>', 'a(b"c' },
	{ 'Backspace in the command line', 'a.md', '', ':echo ab<Backspace>c<Enter>', 'ac' },

	-- together with more/pencil.lua and more/table.lua
	{ 'wraps in front of a bracket', 'a.md', '', 'iaaaa bbbb cccc (ddddd e) f',
		'aaaa bbbb cccc\n(ddddd e) f' },
	{ 'wraps inside brackets', 'a.md', '', 'iaaaa (bbbb cccc dddd eeee) f',
		'aaaa (bbbb cccc dddd\neeee) f' },
	{ 'brackets in a table', 'a.md', '', 'i| (a) |', '| (a) |' },
}

run_cases(cases, function() pencil.width = 20 end)
