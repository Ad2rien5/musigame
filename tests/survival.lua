package.path = "./src/game/?.lua;" .. package.path
love = { keyboard = {
    isDown = function()
        return false
    end,
} }
local Arena = require("arena")
local safe = require("ai.path_safety")
local analyze = require("audio.analyze")
local function arena()
    return Arena.new(
        { list = {}, beats = { 0.5, 1, 1.5 }, bpm = 120, survival = true, director = true },
        "Normal",
        true,
        true
    )
end

local function dash(time, risk)
    local a = arena()
    a:update(time)
    if risk then
        local shot = { x = 870, y = 450, size = 8 }
        a.groups = { { pattern = "burst", start = 0, stop = 2, manager = { enemys = { shot } } } }
        a.phase = "hunt"
    end
    local before = a.score
    a:dash(time)
    return a, a.score - before
end
local free, bonus = dash(0.91, false)
assert(free.player.cooldown == 0.6 and bonus == 0 and not free.flash)
local perfect, reward = dash(1.09, true)
assert(perfect.cleared == 1 and #perfect.returns == 1 and reward > 0)
assert(dash(0.84, true).player.cooldown == 0.8)
assert(dash(0.839, true).player.cooldown == 1.2)
local a = arena()
assert(not safe(a, nil, { x = 800, y = 450, radius = 900, start = 0.75, stop = 1.5 }))
assert(safe(a, nil, { x = 800, y = 450, radius = 116, start = 0.75, stop = 1.5 }))
local shot = {}
for _ = 1, 2 do
    a:contact(shot, 24)
    a:contact(shot, 40)
end
assert(a.grazes == 1 and a.combo > 1)
a:update(6)
assert(a.combo == 1 and #a.hits > 0)
for _, fps in ipairs({ 30, 60, 144 }) do
    local level = arena()
    for i = 1, 4 * fps + 2 do
        level:update(i / fps)
    end
    assert(level.zone and level.zone.start - level.time > 0.7)
    level.player.x = 1050
    level:update(5.5)
    assert(#level.hits == 0)
end

-- Three unseen test signals, each with a different rhythm, timbre and dynamic range.
for i, period in ipairs({ 8000, 4000, 3200 }) do
    local sound = {
        getSampleRate = function()
            return 8000
        end,
        getChannelCount = function()
            return 1
        end,
        getSampleCount = function()
            return 8000 * 18
        end,
        getSample = function(_, n)
            if n > 64000 and n < 72000 then
                return 0
            end
            return (0.02 + ((n % period) < 240 and 0.75 or 0))
                * math.sin(n * i * 0.11)
                * (i == 1 and 0.1 or 1)
        end,
    }
    local events, _, beats, _, _, tempos, _, rests = analyze(sound)
    assert(#events > 2 and #beats >= 10 and #rests > 0)
    assert(math.abs(tempos[1].bpm - 480000 / period) < 3)
    local _, _, again = analyze(sound)
    assert(table.concat(again, ",") == table.concat(beats, ","))
end
print("PASS: safety, dash boundaries, anti-camping, near miss and synthetic analysis")
