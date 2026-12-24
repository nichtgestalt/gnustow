-- crossfade.lua - blend one track into the next (used by musicfinder --playlist)
--
-- Not in scripts/, so mpv does not load it by itself:
--   mpv --script=~/.config/mpv/crossfade.lua --script-opts=crossfade-seconds=6
--
-- How it works: a track stops N seconds before its end. The next one starts
-- right there, and an audio filter mixes the missing end of the old track into
-- its beginning. Skipping by hand changes the track at once, without a fade.

local options = { seconds = 6 }
require("mp.options").read_options(options, "crossfade")
local fade = options.seconds

local current -- path and cut position of the playing track, if it is cut
local tail    -- the same for the track that just ended, until it is mixed in
local mixing = false

-- Escape a file name for a filter option inside a filter graph
local function escape(s)
    s = s:gsub("[\\':]", "\\%0")
    return (s:gsub("[\\'%[%],;]", "\\%0"))
end

local function graph(t)
    local format = "aformat=sample_rates=48000:channel_layouts=stereo"
    -- seek a bit early and trim, because seeking alone is not exact
    return string.format(
        "[in]%s,afade=t=in:d=%f:curve=qsin[new];" ..
        "amovie=filename=%s:seek_point=%f,atrim=start=%f,asetpts=PTS-STARTPTS," ..
        "%s,afade=t=out:d=%f:curve=qsin[old];" ..
        "[new][old]amix=inputs=2:duration=first:normalize=0[out]",
        format, fade, escape(t.path), math.max(t.cut - 2, 0), t.cut, format, fade)
end

mp.add_hook("on_load", 50, function()
    mixing = false
    if tail then
        mp.set_property_native("file-local-options/af",
            { { name = "lavfi", params = { graph = graph(tail) } } })
        mixing = true
        tail = nil
    end
end)

mp.add_hook("on_preloaded", 50, function()
    current = nil
    local duration = mp.get_property_number("duration")
    local last = mp.get_property_number("playlist-pos", 0) + 1
        >= mp.get_property_number("playlist-count", 0)
    -- the last track and very short ones are played to the end
    if last or not duration or duration < 3 * fade then return end
    current = { path = mp.get_property("path"), cut = duration - fade }
    mp.set_property("file-local-options/end", string.format("%f", current.cut))
end)

mp.register_event("end-file", function(event)
    tail = event.reason == "eof" and current or nil
    current = nil
end)

-- A seek restarts the filter, which would play the old track once more
mp.register_event("seek", function()
    if mixing then
        mixing = false
        mp.set_property_native("af", {})
    end
end)
