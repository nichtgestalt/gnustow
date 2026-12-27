-- Used by the tests of the vis plugins. Returns a function that runs test
-- cases when vis has started: each case opens a new file, presses the keys and
-- compares the text with what is expected. before() is called for every case.
-- Case: { name, file name, text in the file before, keys, expected text }

local work = os.getenv('WORK')

local function write(path, text)
	local f = assert(io.open(path, 'w'))
	f:write(text)
	f:close()
end

local function run(n, case, before_case)
	local name, file, before, keys, expected = table.unpack(case)
	local dir = work .. '/' .. n
	os.execute("mkdir -p '" .. dir .. "'")
	write(dir .. '/' .. file, before)
	if before_case then before_case() end
	vis:command('e! ' .. dir .. '/' .. file)
	vis:feedkeys(keys .. '<Escape>')
	local text = vis.win.file:content(0, vis.win.file.size)
	vis:command('w')
	if text == expected then return 'ok      ' .. name end
	return 'FAILED  ' .. name .. '\n--- expected\n' .. expected .. '\n--- got\n' .. text .. '\n---'
end

return function(cases, before_case)
	vis.events.subscribe(vis.events.START, function()
		local result = {}
		for n, case in ipairs(cases) do
			local ok, line = pcall(run, n, case, before_case)
			result[#result + 1] = ok and line or 'FAILED  ' .. case[1] .. ': ' .. tostring(line)
		end
		write(work .. '/result', table.concat(result, '\n') .. '\n')
		write(work .. '/done', '')
		vis:command('qall!')
	end)
end
