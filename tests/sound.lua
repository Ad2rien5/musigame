-- The song and the run belong together: late headphones move the whole game, the
-- filter closes before a drop, and a run never ends with a cut.
package.path = "./src/game/?.lua;" .. package.path
local id = "db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5"
local function read(path)
    local f = io.open("src/game/" .. path, "rb")
    local bytes = f and f:read("*a")
    if f then
        f:close()
    end
    return bytes
end
local keys, played = {}, {}
love = {
    filesystem = {
        read = read,
        write = function()
            return true
        end,
        getInfo = function() end,
        remove = function() end,
    },
    keyboard = {
        isDown = function(...)
            for _, k in ipairs({ ... }) do
                if keys[k] then
                    return true
                end
            end
            return false
        end,
    },
}
package.loaded["audio.fx"] = {
    play = function(_, name)
        played[name] = (played[name] or 0) + 1
    end,
}
package.loaded["profile"] = { save = function() end }
package.loaded["system"] = { analyzer = function() end }
local Run = require("music_run.controller")

local function source(plain)
    local x = { at = 0, rate = 1, loud = 1, on = false, gain = 1 }
    function x:play()
        self.on = true
        return true
    end
    function x:pause()
        self.on = false
    end
    function x:stop()
        self.on, self.at = false, 0
    end
    function x:seek(t)
        self.at = t
    end
    function x:tell()
        return self.at
    end
    function x:isPlaying()
        return self.on
    end
    function x:setVolume(v)
        self.loud = v
    end
    if not plain then
        function x:setPitch(v)
            self.rate = v
        end
        function x:setFilter(f)
            self.gain = f and f.highgain or 1
        end
    end
    return x
end

local function open(delay, plain)
    local sound = source(plain)
    local s = {
        volume = 80,
        delay = delay,
        mode = "normal",
        records = {},
        ranks = {},
        habits = false,
        director = false,
        track = { id = "demo", audioId = id, source = sound, duration = 64 },
    }
    Run.open(s)
    assert(s.run.chart and s.run.mode == "count")
    return s, sound
end
local function step(s, sound, dt)
    if sound.on then
        sound.at = sound.at + dt * sound.rate
    end
    Run.update(s, dt)
end
local function start(s, sound)
    while s.run.mode == "count" do
        step(s, sound, 0.02)
    end
end

-- With a delay everything happens that much later in the sound: the picture, the shots
-- and the collisions follow one clock, so the same path ends in the same run.
local function fly(delay)
    local s, sound = open(delay)
    start(s, sound)
    local a, late = s.run.arena, delay / 1000
    while a.time < 30 and a.hp > 0 do
        local t = a.time
        keys = { left = t % 4 < 2, right = t % 4 >= 2, up = t % 3 < 1 }
        step(s, sound, 0.02)
        assert(a.hp <= 0 or a.time <= a.from or math.abs(sound.at - late - a.time) < 1e-6)
    end
    keys = {}
    return a, sound.at
end
local near, heard = fly(0)
local far, later = fly(300)
assert(near.hp == far.hp and near.memory.hits == far.memory.hits)
assert(math.abs(near.player.x - far.player.x) < 12 and math.abs(near.time - far.time) < 0.03)
assert(math.abs(later - heard - 0.3) < 0.03, "the delay does not move the game")

-- The filter closes over the last two beats before a drop and is open right after it.
do
    local s, sound = open(0)
    start(s, sound)
    local a, plan = s.run.arena, s.run.chart.plan
    local at = assert(plan.blasts and plan.blasts[1], "the song has no drop")
    local before, last
    while a.time < at + 0.3 do
        a.immune = 1e9
        step(s, sound, 0.02)
        if a.time < at - 2 * plan.beat - 0.05 then
            before = sound.gain
        elseif a.time < at - 0.05 then
            last = sound.gain
        end
    end
    assert(before == 1 and last < 0.15 and sound.gain == 1, "the drop does not open the sound")
end

-- A lost song slows down with the picture frozen, a survived one fades out.
for _, plain in ipairs({ false, true }) do
    local s, sound = open(0, plain)
    start(s, sound)
    while s.run.arena.time < 5 do
        step(s, sound, 0.02)
    end
    local a, volume = s.run.arena, sound.loud
    a.hp = 0
    step(s, sound, 0.02)
    local frozen, took = a.time, 0
    assert(s.run.mode == "ending" and sound.on)
    while s.run.mode == "ending" do
        step(s, sound, 0.02)
        took = took + 0.02
        assert(s.run.mode ~= "ending" or plain or sound.rate < 1 and sound.loud < volume)
    end
    assert(s.run.mode == "lost" and a.time == frozen and took > 0.8 and took < 1.2)
    assert(not sound.on and sound.rate == 1 and played.lost)
    -- Another try does not wait, not even for the end of the sound.
    Run.key(s, "r")
    start(s, sound)
    step(s, sound, 0.02)
    s.run.arena.hp = 0
    step(s, sound, 0.02)
    assert(s.run.mode == "ending")
    Run.key(s, "r")
    assert(s.run.mode == "count" and sound.rate == 1 and sound.loud == 0.8 and not s.run.ending)
    start(s, sound)
    a = s.run.arena
    a.time, sound.at = a.finish - 0.05, a.finish - 0.05
    a.immune = 1e9
    step(s, sound, 0.1)
    assert(s.run.mode == "ending" and s.run.ending.mode == "won")
    for _ = 1, 80 do
        step(s, sound, 0.02)
    end
    assert(s.run.mode == "won" and sound.rate == 1 and not sound.on)
end

-- The setting is kept, within its limits.
package.loaded["profile"] = nil
local kept
love.filesystem.write = function(name, bytes)
    kept = name == "preferences.json" and bytes or kept
    return true
end
love.filesystem.getInfo = function(name)
    return name == "preferences.json" and kept and {} or nil
end
love.filesystem.read = function(name)
    return name == "preferences.json" and kept or nil
end
local Profile = require("profile")
for _, pair in ipairs({ { 180, 180 }, { 900, 350 }, { -5, 0 } }) do
    local s = { records = {} }
    Profile.load(s)
    s.delay = pair[1]
    Profile.save(s)
    Profile.load(s)
    assert(s.delay == pair[2], "the sound delay is not kept")
end
print("PASS sound: delay, filter before a drop, endings")
