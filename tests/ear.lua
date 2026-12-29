package.path = "./src/game/?.lua;./?.lua;" .. package.path
local listen = require("audio.melody")
local sim = require("music_run.runtime")
local Themes = require("music_run.themes")
local pi, sin = math.pi, math.sin

-- Six seconds: a voice in the middle climbs in steps for four seconds and falls silent,
-- while an instrument plays on the left and right in opposite phase.
local rate = 11025
local function voice(t)
    if t >= 4 then
        return 0
    end
    local f, x = 200 * 1.25 ^ math.floor(t), 0
    for h = 1, 4 do
        x = x + sin(2 * pi * h * f * t) / h
    end
    return 0.25 * x
end
local sound = {}
function sound:getSampleRate()
    return rate
end
function sound:getChannelCount()
    return 2
end
function sound:getSampleCount()
    return 6 * rate
end
function sound:getSample(i, channel)
    local t = i / rate
    return voice(t) + (channel == 1 and 1 or -1) * 0.12 * sin(2 * pi * 330 * t)
end
local ear = listen(sound)
local function mean(list, from, to)
    local sum = 0
    for i = from * 25 + 4, to * 25 - 3 do
        sum = sum + list[i]
    end
    return sum / ((to - from) * 25 - 6)
end
assert(#ear.pitch == 151 and #ear.vocals == 151)
for _, layer in pairs(ear) do
    for _, x in ipairs(layer) do
        assert(x >= 0 and x <= 1)
    end
end
assert(mean(ear.vocals, 0, 4) > 0.6 and mean(ear.vocals, 5, 6) < 0.1, "the voice was not told apart")
for second = 1, 3 do
    assert(
        mean(ear.pitch, second, second + 1) > mean(ear.pitch, second - 1, second) + 0.05,
        "the tune climbs"
    )
end

-- A quick estimate uses the ear, and still works without one.
local bands, levels = {}, {}
for i = 1, 151 do
    bands[i], levels[i] = { 0.4, 0.5, 0.3 }, 0.6
end
local track = { duration = 6, levels = levels, bands = bands, events = { list = {}, beats = {} } }
assert(not sim.basic(track).ear and sim.basic(track).features.vocals[50] == 0)
track.ear = ear
local c = sim.basic(track)
assert(c.ear and c.features.vocals[50] > 0.5 and #c.features.vocals == #levels)

-- Its melody is not sure enough to lead the way, so the way out swings with the bars.
local scene = { bars = {}, shapes = {}, stop = 16 }
for i = 1, 8 do
    scene.bars[i] = { time = 2 * i - 2 }
end
for i = 1, 16 do
    scene.shapes[i] = { theme = { from = "top", ways = "door" }, gap = 120, time = i - 1 }
end
Themes.steer(c, scene, { steer = 1 }, function()
    error("the melody was asked")
end)
local low, high = 1, 0
for _, q in ipairs(scene.shapes) do
    low, high = math.min(low, q.door), math.max(high, q.door)
end
assert(low < 0.2 and high > 0.8)
print("PASS ear: the quick estimate tells the voice from the music")
