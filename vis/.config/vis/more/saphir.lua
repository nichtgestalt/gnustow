-- saphir.lua: wiki-style link plugin for vis (0.9), active in Markdown files only
--
-- Normal mode:
--   <Enter>      Cursor on a word: the word becomes [word](word.md) and that file is opened.
--                Cursor on an existing Markdown link [text](target): the target is opened.
--                Text files open in vis, everything else in an external program chosen by
--                the MIME type of the file (see "Configuration").
--   <Backspace>  Back to the previous file (only in files opened with <Enter>, including
--                non-Markdown files such as notes.txt that were opened in vis by a link).
--   <C-h>        Same as <Backspace>.
--
-- Link targets:
--   [Text](notes.md)                    Markdown page (created if it does not exist)
--   [Text](notes.md#Heading)            Markdown page, cursor jumps to that heading
--   [Text](#Heading)                    heading in the current file
--   [Text](pdf/script.pdf#page=12)      {page} = 12
--   [Text](videos/demo.webm#t=1:23)     {time} = 83  (also #t=83 or #t=1:02:03)
--   [Text](https://example.org/#x)      URL, passed on unchanged (fragment included)
--   Relative paths start at the directory of the current file; ~/... and /... work too.
--
-- Configuration in visrc.lua:
--   local saphir = require('more.saphir')
--   saphir.rules = {
--     { match = { 'image/gif', 'image/png' }, cmd = 'mpv --force-window=yes {file}' },
--     { match = 'inode/directory',            cmd = 'nautilus {file}' },
--     { match = 'text/x-lua',                 vis = true },
--   }
--   saphir.fallback = 'xdg-open {file}'
--
--   Rules are checked top to bottom, the first match wins. saphir.rules is checked before
--   saphir.defaults, so you only need to list what differs from the defaults.
--   match:  one pattern or a list of patterns. '*' matches anything.
--           Files are matched by MIME type ('file --mime-type'), URLs by the URL itself
--           ('https://*'). Missing files cannot be inspected: a missing .md/.markdown file
--           is created in vis, any other missing file only produces a message.
--           .md/.markdown files always open in vis, whatever their MIME type.
--   vis:    true opens the target in vis.
--   cmd:    shell command; placeholders:
--             {file}  absolute path (already quoted for the shell; the URL for URLs)
--             {url}   same as {file}
--             {page}  page from #page=N, default 1
--             {time}  seconds from #t=..., default 0
--             {mime}  MIME type (quoted)
--           Or a function(t) receiving { file, url, page, time, mime, heading } that returns
--           a command string, or nil if it handled everything itself.
--   Commands run detached (setsid), so vis stays usable. Fragments that do not fit the
--   target (e.g. #page= on a video) are ignored and the file opens from the start.

-- In vis, `vis` is a global variable (require('vis') only returns `true`)
local vis = vis

local M = {}

M.rules = {}

M.defaults = {
  { match = { 'text/*', 'inode/x-empty', 'application/json' }, vis = true },
  { match = 'inode/directory', cmd = 'nautilus {file}' },
  { match = 'application/pdf', cmd = 'zathura -P {page} {file}' },
  { match = { 'video/*', 'audio/*', 'application/ogg' },
    cmd = 'mpv --force-window=yes --start={time} {file}' },
  { match = { 'http://*', 'https://*' }, cmd = 'firefox {url}' },
}

M.fallback = 'xdg-open {file}'

-- Navigation stack: { name = file name of the target, origin = absolute path of the origin,
--                     cursor = cursor position in the origin, split = true if vis opened a new window }
local stack = {}

-- True while navigate() opens a link target with :e. The WIN_OPEN handler then maps the
-- back keys even if the target is no Markdown file (e.g. notes.txt opened in vis).
local opening = false

local function dirname(path)
  local dir = path:match("^(.*)/[^/]*$")
  if dir == nil then return "." end
  if dir == "" then return "/" end
  return dir
end

local function join(dir, rel)
  if dir:sub(-1) == "/" then return dir .. rel end
  return dir .. "/" .. rel
end

-- Quote a path as an argument for a vis command (nil if impossible)
local function quote_arg(path)
  if path:find('["\n]') then return nil end
  if path:find("[%s']") then return '"' .. path .. '"' end
  return path
end

-- Quote a string for /bin/sh
local function shquote(s)
  return "'" .. (s:gsub("'", "'\\''")) .. "'"
end

local function file_exists(path)
  local f = io.open(path, "r")
  if f then f:close() return true end
  return false
end

-- Split a line into UTF-8 characters: { s = first byte, e = last byte, cp = code point or nil }
-- (no bit operators and no utf8 library, so it also runs on Lua 5.1/LuaJIT)
local function utf8_chars(line)
  local chars = {}
  local i, n = 1, #line
  while i <= n do
    local b = line:byte(i)
    local len = 1
    if b >= 0xC2 and b <= 0xDF then
      len = 2
    elseif b >= 0xE0 and b <= 0xEF then
      len = 3
    elseif b >= 0xF0 and b <= 0xF4 then
      len = 4
    end
    local cp = nil
    if len > 1 and i + len - 1 <= n then
      local base = 0xF0
      if len == 2 then base = 0xC0 elseif len == 3 then base = 0xE0 end
      cp = b - base
      for k = 1, len - 1 do
        local c = line:byte(i + k)
        if c < 0x80 or c > 0xBF then
          cp = nil
          break
        end
        cp = cp * 64 + (c - 0x80)
      end
      if cp == nil then len = 1 end
    else
      len = 1
    end
    if len == 1 then
      cp = (b < 0x80) and b or nil
    end
    chars[#chars + 1] = { s = i, e = i + len - 1, cp = cp }
    i = i + len
  end
  return chars
end

-- Word characters: ASCII letters/digits, underscore, letters of other scripts (umlauts etc.).
-- Punctuation such as „ “ » – … and emoji is not part of a word.
local function is_word_cp(cp)
  if cp == nil then return false end
  if cp < 128 then
    return (cp >= 48 and cp <= 57) or (cp >= 65 and cp <= 90)
      or (cp >= 97 and cp <= 122) or cp == 95
  end
  if cp == 0xAA or cp == 0xB5 or cp == 0xBA then return true end
  if cp < 0xC0 then return false end
  if cp == 0xD7 or cp == 0xF7 then return false end
  if cp < 0x2000 then return true end
  if cp < 0x2C00 then return false end
  if cp < 0x3000 then return true end
  if cp < 0x3040 then return false end
  if cp >= 0xFE00 and cp <= 0xFE6F then return false end
  if cp >= 0x1F000 and cp <= 0x1FAFF then return false end
  return true
end

-- Lower case: ASCII and Latin-1 (incl. Ä, Ö, Ü, É, À ...), independent of the locale
local function lower_name(s)
  s = s:gsub("[A-Z]", function(c)
    return string.char(c:byte() + 32)
  end)
  s = s:gsub("\195([\128-\158])", function(c)
    if c ~= "\151" then -- U+00D7 (×) is not a letter
      return "\195" .. string.char(c:byte() + 32)
    end
  end)
  return s
end

local function file_fullpath(file)
  if file.path then return file.path end
  local name = file.name
  if not name then return nil end
  if name:sub(1, 1) == "/" then return name end
  local pwd = os.getenv("PWD")
  if pwd then return join(pwd, name) end
  return nil
end

local function count_windows()
  local n = 0
  for _ in vis:windows() do n = n + 1 end
  return n
end

local function is_wiki_name(name)
  name = name:lower()
  return name:match("%.md$") ~= nil or name:match("%.markdown$") ~= nil
end

local function is_url(target)
  return target:match("^%a[%w+.%-]*://") ~= nil or target:match("^mailto:") ~= nil
end

local function percent_decode(s)
  return (s:gsub("%%(%x%x)", function(h)
    return string.char(tonumber(h, 16))
  end))
end

-- Return the target of the Markdown link [text](target) that contains column col.
-- %b() allows balanced parentheses in the target: [x](foo_(alt).pdf), [x](<foo (alt).pdf>)
local function find_link(line, col)
  local init = 1
  while true do
    local s, e, target = line:find("%[[^%]]*%](%b())", init)
    if not s then return nil end
    if col >= s and col <= e then return target:sub(2, -2) end
    init = e + 1
  end
end

-- Strip surrounding blanks, <...> and an optional link title ("...")
local function clean_target(target)
  target = target:match("^%s*(.-)%s*$")
  local inner = target:match("^<([^>]*)>")
  if inner then return inner end
  return target:match("^(%S*)")
end

-- "83", "1:23", "1:02:03", "83.5" -> seconds
local function parse_time(s)
  local total = 0
  for part in s:gmatch("[^:]+") do
    local n = tonumber(part)
    if not n then return nil end
    total = total * 60 + n
  end
  return total
end

-- "page=12" -> { page = 12 }, "t=1:23" -> { time = 83 }, anything else -> { heading = ... }
local function parse_fragment(frag)
  local info = {}
  if frag == nil or frag == "" then return info end
  local page = frag:match("^page=(%d+)")
  local t = frag:match("^t=([%d:.]+)")
  if page then
    info.page = tonumber(page)
  elseif t then
    info.time = parse_time(t)
  else
    info.heading = frag
  end
  return info
end

-- Heading text or anchor -> comparable form ("Schulter Anatomie" == "schulter-anatomie")
local function slug(s)
  s = lower_name(s)
  s = s:gsub("%s+", "-")
  s = s:gsub("[^%w%-_\128-\255]", "")
  return s
end

-- Move the cursor to the Markdown heading matching `heading`; false if there is none
local function jump_to_heading(win, heading)
  local want = slug(heading)
  local content = win.file:content(0, win.file.size) or ""
  local pos = 0
  for line in (content .. "\n"):gmatch("([^\n]*)\n") do
    local h = line:match("^#+%s+(.-)%s*#*%s*$")
    if h and slug(h) == want then
      win.selection.pos = pos
      return true
    end
    pos = pos + #line + 1
  end
  return false
end

local function glob_match(glob, s)
  local pat = glob:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
  pat = pat:gsub("%*", ".*")
  return s:match("^" .. pat .. "$") ~= nil
end

local function rule_matches(rule, subject)
  local m = rule.match
  if type(m) == "string" then m = { m } end
  if type(m) ~= "table" then return false end
  for _, glob in ipairs(m) do
    if glob_match(glob, subject) then return true end
  end
  return false
end

local function find_rule(subject)
  for _, list in ipairs({ M.rules or {}, M.defaults or {} }) do
    for _, rule in ipairs(list) do
      if rule_matches(rule, subject) then return rule end
    end
  end
  return nil
end

local function detect_mime(path)
  local p = io.popen("file --brief --dereference --mime-type -- " .. shquote(path) .. " 2>/dev/null")
  if not p then return nil end
  local out = p:read("*l")
  p:close()
  if out == nil or out == "" then return nil end
  return out
end

local function format_number(n)
  if n == math.floor(n) then return string.format("%d", n) end
  return string.format("%.3f", n)
end

local function expand(cmd, t)
  return (cmd:gsub("{(%w+)}", function(key)
    if key == "file" or key == "url" then return shquote(t.file) end
    if key == "page" then return format_number(t.page or 1) end
    if key == "time" then return format_number(t.time or 0) end
    if key == "mime" then return shquote(t.mime or "") end
    return nil -- unknown placeholder: leave it as it is
  end))
end

local function shell_ok(cmd)
  local r = os.execute(cmd)
  return r == true or r == 0
end

-- Start a shell command detached from vis
local function launch(cmd)
  local prog = cmd:match("^%s*(%S+)")
  if prog and not prog:find("=") and not shell_ok("command -v " .. shquote(prog) .. " >/dev/null 2>&1") then
    vis:info("Program not found: " .. prog)
    return
  end
  if not shell_ok("setsid -f sh -c " .. shquote(cmd) .. " </dev/null >/dev/null 2>&1") then
    vis:info("Could not start: " .. cmd)
  end
end

-- Run the command of a rule (or the fallback) for target info t
local function run_external(rule, t)
  local cmd = rule and rule.cmd or M.fallback
  if type(cmd) == "function" then
    local ok, res = pcall(cmd, t)
    if not ok then
      vis:info("saphir: rule failed: " .. tostring(res))
      return
    end
    cmd = res
    if cmd == nil then return end
  end
  if type(cmd) ~= "string" or cmd == "" then
    vis:info("saphir: no command for " .. (t.mime or t.file))
    return
  end
  launch(expand(cmd, t))
end

-- Save the current file (if modified), open the target in vis, remember the way back
local function navigate(origin, cursor, target, heading)
  local win = vis.win
  if win.file.modified then
    if not vis:command("w") then
      vis:info("Saving failed, navigation cancelled")
      return
    end
  end
  local arg = quote_arg(target)
  if not arg then
    vis:info("Invalid file name: " .. target)
    return
  end
  local before = count_windows()
  opening = true
  local ok = vis:command("e " .. arg)
  opening = false
  if not ok then return end
  local split = count_windows() > before
  table.insert(stack, {
    name = vis.win.file.name,
    origin = origin,
    cursor = cursor,
    split = split,
  })
  if heading and not jump_to_heading(vis.win, heading) then
    vis:info("Heading not found: " .. heading)
  end
end

-- Follow the raw target of a link found in the file `origin`
local function follow(raw, origin, dir, cursor)
  local target = clean_target(raw)
  if target == "" then
    vis:info("Link has no target")
    return
  end

  if is_url(target) then
    local t = { file = target, url = target }
    run_external(find_rule(target), t)
    return
  end

  local path, frag = target:match("^([^#]*)#?(.*)$")
  path = percent_decode(path)
  local f = parse_fragment(percent_decode(frag))

  -- [text](#Heading): jump inside the current file
  if path == "" then
    if not f.heading then
      vis:info("Link has no file target")
    elseif not jump_to_heading(vis.win, f.heading) then
      vis:info("Heading not found: " .. f.heading)
    end
    return
  end

  if path:sub(1, 2) == "~/" then
    local home = os.getenv("HOME")
    if not home then
      vis:info("HOME is not set")
      return
    end
    path = join(home, path:sub(3))
  elseif path:sub(1, 1) ~= "/" then
    path = join(dir, path)
  end

  local exists = file_exists(path)
  if is_wiki_name(path) then
    navigate(origin, cursor, path, exists and f.heading or nil)
    return
  end
  if not exists then
    vis:info("File not found: " .. path)
    return
  end

  local mime = detect_mime(path)
  if not mime then
    vis:info("Could not detect the MIME type (is 'file' installed?), using the fallback")
  end
  local rule = mime and find_rule(mime) or nil
  if rule and rule.vis then
    navigate(origin, cursor, path, f.heading)
    return
  end
  run_external(rule, {
    file = path, url = path, mime = mime,
    page = f.page, time = f.time, heading = f.heading,
  })
end

local function on_enter()
  local win = vis.win
  local file = win.file
  local fullpath = file_fullpath(file)
  if not fullpath then
    vis:info("The file has no name yet, save it first with :w name.md")
    return
  end
  local dir = dirname(fullpath)

  local pos = win.selection.pos
  local content = file:content(0, file.size) or ""
  if pos >= #content then
    vis:info("No word under the cursor")
    return
  end

  -- Line around the cursor (byte indices, 1-based)
  local i = pos + 1
  local ls = i
  while ls > 1 and content:byte(ls - 1) ~= 10 do ls = ls - 1 end
  local le = content:find("\n", i, true)
  le = le and (le - 1) or #content
  local line = content:sub(ls, le)
  local col = i - ls + 1

  -- 1. Cursor on an existing link: follow it
  local target = find_link(line, col)
  if target then
    follow(target, fullpath, dir, pos)
    return
  end

  -- 2. Cursor on a word: create a link
  local chars = utf8_chars(line)
  local idx = nil
  for k, ch in ipairs(chars) do
    if col >= ch.s and col <= ch.e then
      idx = k
      break
    end
  end
  if not idx or not is_word_cp(chars[idx].cp) then
    vis:info("No word under the cursor")
    return
  end
  local a, b = idx, idx
  while a > 1 and is_word_cp(chars[a - 1].cp) do a = a - 1 end
  while b < #chars and is_word_cp(chars[b + 1].cp) do b = b + 1 end
  local ws, we = chars[a].s, chars[b].e

  local word = line:sub(ws, we)
  local filename = lower_name(word) .. ".md"
  local newpath = join(dir, filename)
  if newpath == fullpath then
    vis:info("The link would point to the current file")
    return
  end

  local s0 = (ls - 1) + (ws - 1) -- start of the word (0-based)
  local e0 = (ls - 1) + we       -- end of the word (exclusive)
  file:insert(e0, "](" .. filename .. ")") -- insert at the end first so s0 stays valid
  file:insert(s0, "[")

  navigate(fullpath, pos + 1, newpath) -- +1: the inserted "[" is before the cursor
end

local function on_back()
  local win = vis.win
  local top = stack[#stack]
  if not top or win.file.name ~= top.name then
    vis:feedkeys("h") -- no wiki navigation active: default behaviour (one character left)
    return
  end
  if win.file.modified and not vis:command("w") then
    vis:info("Saving failed, staying in this file")
    return
  end
  local ok
  -- A stale entry (window closed with :q) may claim a split; never close the last window
  if top.split and count_windows() > 1 then
    ok = vis:command("q")
  else
    local arg = quote_arg(top.origin)
    ok = arg ~= nil and vis:command("e " .. arg)
    if ok then
      local w = vis.win
      w.selection.pos = math.max(0, math.min(top.cursor, w.file.size - 1))
    end
  end
  if ok then table.remove(stack) end
end

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
  local name = win.file and win.file.name
  local wiki = name ~= nil and is_wiki_name(name)
  if not wiki and not opening then return end
  -- Link creation only in Markdown files; the way back in every file opened by a link
  if wiki then
    win:map(vis.modes.NORMAL, "<Enter>", on_enter, "Saphir: create or follow link")
  end
  win:map(vis.modes.NORMAL, "<Backspace>", on_back, "Saphir: back to the previous file")
  win:map(vis.modes.NORMAL, "<C-h>", on_back, "Saphir: back to the previous file")
end)

return M
