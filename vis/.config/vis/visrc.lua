require('vis')
require('more.snippets')
require('more.keybindings')
require('more.table')
require('more.pencil')
require('more.autoclose')
local saphir = require('more.saphir')

-- saphir: which program opens which link target (first match wins,
-- checked before the defaults in more/saphir.lua)
saphir.rules = {
	{ match = 'image/svg+xml',      cmd = 'xdg-open {file}' },
	{ match = 'image/*',            cmd = 'mpv --force-window=yes --loop-file=inf --image-display-duration=inf {file}' },
	{ match = 'inode/directory',    cmd = 'nautilus {file}' },
	{ match = { 'http://*', 'https://*' }, cmd = 'firefox {url}' },
}
saphir.fallback = 'xdg-open {file}'

-- global settings: applied once at startup
vis.events.subscribe(vis.events.INIT, function()
	vis:command('set theme breeze')
	vis:command('set shell /bin/sh')
	vis:map(vis.modes.VISUAL, ' y', function()
		vis:feedkeys('"+y')
		vis:info('In Zwischenablage kopiert')
	end, 'Auswahl ins System-Clipboard kopieren')
end)

-- window settings: applied to every new window
vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	vis:command('set number')
	vis:command('set relativenumber')
	vis:command('set showeof off')
	--vis:command('set showtabs false')
	--vis:command('set wrapcolumn 115')
	--vis:command('set breakat " -"')
end)

local colorizer = require('more/vis-colorizer')
colorizer.three = false -- (optional) diables three digit hex colors
colorizer.six   = true  -- (enabled by default) six digit hex colors
