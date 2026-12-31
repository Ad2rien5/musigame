require("love.filesystem")
-- The thread in which the AI designs the attacks of a new song.
-- Off as in main.lua. This thread has a Lua of its own, and here the crash was seen.
require("jit").off()
local bytes, channel, stop = ...
local json = require("vendor.json")
local Themes = require("music_run.themes")
local Composer = require("music_run.composer")
local sim = require("music_run.runtime")

-- Somebody is waiting for this one, so the search is a little smaller.
Composer.crowd, Composer.rounds = 10, 3

local cache = {}
local function fresh(mode)
    if not cache[mode] then
        local c = json.decode(bytes)
        c.mode, c.themes = mode, false
        cache[mode] = sim.compile(c)
    end
    return cache[mode]
end
local function design()
    local first = fresh("normal")
    local others = Composer.library(Themes.all(), first.audioId)
    local x = Composer.design(fresh, first.audioId, others, function(_, tried, heard)
        if stop:getCount() > 0 then
            error("stopped", 0)
        end
        channel:push({ tried = tried, heard = heard })
    end)
    x = x or { none = true, version = Themes.version }
    x.quick = Themes.quick(first)
    assert(love.filesystem.write(Themes.file(first.audioId), json.encode(x)))
end
-- An error must not close the game. Without a result the known machines play.
local ok, why = pcall(design)
if not ok and why ~= "stopped" then
    print("No attacks designed: " .. tostring(why))
end
