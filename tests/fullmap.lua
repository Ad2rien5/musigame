-- The full map of a new song stays when the game opens it and still has to design its attacks.
-- A broken map goes, so that the analysis can run again.
package.path = "./src/game/?.lua;" .. package.path
local function noop() end
local name = "db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5"
local f = assert(io.open("src/game/assets/mr-" .. name .. "-htdemucs-1.json"))
local id = ("a"):rep(64)
local map = f:read("*a"):gsub(name, id)
f:close()
local cache, files, started = "mr-" .. id .. "-htdemucs-1.json", {}, {}
love = {
    system = {
        getOS = function()
            return "Linux"
        end,
    },
    filesystem = {
        read = function(path)
            return files[path]
        end,
        write = function(path, bytes)
            files[path] = bytes
            return true
        end,
        remove = function(path)
            files[path] = nil
        end,
        getInfo = noop,
    },
    thread = {
        newChannel = function()
            return { push = noop, pop = noop }
        end,
        newThread = function(path)
            started[#started + 1] = path
            local thread = { start = noop, getError = noop }
            function thread.isRunning()
                return true
            end
            return thread
        end,
    },
    graphics = {},
}
package.loaded["audio.fx"] = { play = noop }
local Run = require("music_run.controller")
require("system").analyzer = function()
    return true
end
local source = setmetatable({}, {
    __index = function()
        return noop
    end,
})
local duration = require("vendor.json").decode(map).duration
local function open()
    local s = { mode = "normal", volume = 0, ranks = {}, records = {} }
    s.track = { audioId = id, duration = duration, source = source, name = "New", path = "x", events = {} }
    Run.open(s)
    return s.run
end
files[cache] = map
local r = open()
assert(r.mode == "design" and r.waiting and not r.waiting.basic, "the full map is not used: " .. r.mode)
assert(files[cache], "a good map was deleted")
assert(#started == 1 and started[1]:find("designer"), "the analysis runs again")
files[cache] = "{ broken"
r = open()
assert(r.mode == "loading" and not files[cache], "a broken map stays")
print("PASS: a full map waits for its attacks and is not deleted")
