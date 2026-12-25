package.path = "./src/game/?.lua;" .. package.path
local now
local audio = {
    stop = function() end,
    play = function()
        return true
    end,
    isPlaying = function()
        return true
    end,
    seek = function(_, t)
        now = t
    end,
    tell = function()
        return now
    end,
    setVolume = function() end,
}
love = { keyboard = {
    isDown = function(k)
        return k == "lshift"
    end,
} }
package.loaded["audio.tracks"] = {
    demo = function(id)
        local f = assert(io.open("src/game/assets/" .. id .. ".json"))
        local events = require("audio.events").new(f:read("*a"), 230)
        f:close()
        return { source = audio, events = events, id = id }
    end,
}
local lesson = require("tutorial")
local original = { source = audio }
local s = { track = original, volume = 60 }
lesson.open(s, false)
local function advance(dt)
    now = now + dt
    return lesson.update(s)
end
s.arena.player.x = 1075
advance(0.1)
advance(1)
assert(s.lesson.index == 2)
advance(0.1)
s.arena.player.x = 1050
advance(1.4)
advance(1)
assert(s.lesson.index == 3)
s.arena:dash(now)
advance(0.1)
advance(1)
assert(s.lesson.index == 4)
advance(0.01)
advance(s.arena.beat.eta)
assert(s.arena:dash(now) == "perfect" and s.arena.flash)
advance(0.1)
assert(advance(1))
lesson.close(s)
assert(s.track == original)
print("PASS: four survival lessons and track restoration")
