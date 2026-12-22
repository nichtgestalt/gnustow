local M = {
  -- Text on light colors is dark, on dark colors light.
  -- "#010101" instead of "#000000": vis 0.9 (curses) mixes up pure black
  -- with another palette slot and would show it in a random color.
  text_colors = {
    dark = "#010101",
    light = "#ffffff"
  },
  -- Highlight six digit hex color codes
  six = true,
  -- Highlight three digit hex color hexcodes
  three = false,
  -- Highlight 0xRRGGBB and 0xRRGGBBAA color codes (e.g. mango config)
  zerox = true,
  -- Highlight bare RRGGBB codes in quotes, e.g. '232627' (conky config)
  quoted = true,
}

local styleIdStack = {}

M.styleIdIterator = function()
	local i = 0
	local MAX_STYLE_ID = 64 -- UI_STYLE_LEXER_MAX = 64
	return function()
		i = i + 1
		if i <= MAX_STYLE_ID then
			return i
		end
		return nil
	end
end

M.initStyleIds = function()
	styleIdStack = {}
		for i in M.styleIdIterator() do
			table.insert(styleIdStack, i)
	end
end

M.initStyleIds()

M.extract_hex_colors = function(input_string)
	local matches = {}

	-- #rgb and #rrggbb (CSS, themes, ...)
	local pos = 1
	while true do
		local s, e, hex = input_string:find("#(%x+)", pos)
		if s == nil then
			break
		end
		if (hex:len() == 3 and M.three) or (hex:len() == 6 and M.six) then
			table.insert(matches, { starts = s, ends = e, hex = hex })
		end
		pos = e + 1
	end

	-- 0xRRGGBB and 0xRRGGBBAA (mango, river, ...): the alpha part is ignored.
	-- Only standalone numbers count, so names like abc0x123456 are skipped.
	if M.zerox then
		pos = 1
		while true do
			local s, e, hex = input_string:find("0[xX](%x+)", pos)
			if s == nil then
				break
			end
			local before = s > 1 and input_string:sub(s - 1, s - 1) or ""
			if not before:match("[%w_]") and (hex:len() == 6 or hex:len() == 8) then
				table.insert(matches, { starts = s, ends = e, hex = hex:sub(1, 6) })
			end
			pos = e + 1
		end
	end

	-- 'RRGGBB' and "RRGGBB" (conky, ...): exactly six hex digits between
	-- matching quotes. Only the digits are colored, not the quotes.
	if M.quoted then
		pos = 1
		while true do
			local s, e, hex = input_string:find("(['\"]%x%x%x%x%x%x['\"])", pos)
			if s == nil then
				break
			end
			if hex:sub(1, 1) == hex:sub(-1) then
				table.insert(matches, { starts = s + 1, ends = e - 1, hex = hex:sub(2, 7) })
				pos = e + 1
			else
				-- mismatched quotes ('abcdef"): the closing one may open the next match
				pos = e
			end
		end
	end

	-- draw() expects the matches in text order
	table.sort(matches, function(x, y) return x.starts < y.starts end)

	return matches
end

-- Relative luminance of an sRGB color (0 = black, 1 = white), as defined by WCAG
M.luminance = function(r, g, b)
	local function channel(c)
		c = c / 255
		if c <= 0.03928 then
			return c / 12.92
		end
		return ((c + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
end

M.draw = function(win, colors)
	local offset = win.viewport['bytes'].start
	for i, color in ipairs(colors) do
		local fg = M.text_colors.light

		if color.hex:len() == 3 then
			color.hex = string.gsub(color.hex,
				"([0-9a-fA-F])([0-9a-fA-F])([0-9a-fA-F])",
				"%1%1%2%2%3%3")
		end

		local r = tonumber(color.hex:sub(1, 2), 16)
		local g = tonumber(color.hex:sub(3, 4), 16)
		local b = tonumber(color.hex:sub(5, 6), 16)

		-- Pick the text color with the higher contrast (WCAG relative luminance).
		-- Black wins above a luminance of about 0.179, white below.
		if M.luminance(r, g, b) > 0.179 then
			fg = M.text_colors.dark
		end

		local id = table.remove(styleIdStack)

		-- same vis 0.9 bug as above: pure black as background shows a random color
		local back = color.hex:lower() == "000000" and "010101" or color.hex
		local style = "fore:" .. fg .. ",back:#" .. back
		-- vis 0.9 only has win:style_define, newer vis (git) only vis.ui:style_define
		local defined
		if vis.ui.style_define then
			defined = vis.ui:style_define(id, style)
		else
			defined = win:style_define(id, style)
		end
		if not defined then
			break
		end
		win:style(id, color.starts - 1 + offset, color.ends - 1 + offset)
		table.insert(styleIdStack, id)
		if color.ends >= win.viewport['bytes'].finish then
			break
		end
	end
end

M.on_higlight = function(win)
	local content = win.file:content(win.viewport['bytes'])
	local hex_colors = M.extract_hex_colors(content)
	M.draw(win, hex_colors)
end

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, M.on_higlight)

return M
