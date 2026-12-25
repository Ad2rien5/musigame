package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local D = require("music_run.director")
local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Memory = require("music_run.memory")

local function chart()
    local f = { energy = {}, bass = {}, pitch = {}, kick = {}, snare = {}, timbre = {} }
    for i = 1, 1501 do
        f.energy[i], f.bass[i], f.pitch[i], f.kick[i], f.snare[i], f.timbre[i] =
            0.82, 0.6, 0.5, i % 12 == 1 and 1 or 0, 0.4, 0.4
    end
    local c = { fps = 25, duration = 60, features = f, gameplayEvents = {}, sections = {} }
    for i = 0, 9 do
        c.sections[i + 1] = { time = 6 * i, phrase = i }
        c.gameplayEvents[i + 1] = { time = 6 * i + 2, kind = "gate", phrase = i }
    end
    return M.prepare(c)
end

local c = chart()
local previous
for _, fps in ipairs({ 30, 60, 144 }) do
    local a = M.new(c, 0, 60, true)
    a.immune = 100
    local launched = {}
    local pairsSeen = 0
    for frame = 1, 60 * fps do
        M.update(a, frame / fps, 0, 0)
        assert(a.level == math.min(5, math.floor(frame / (12 * fps)) + 1))
        assert(#a.active <= 2)
        if #a.active == 2 then
            assert(a.level >= 3 and a.active[2].shots)
            pairsSeen = pairsSeen + 1
        end
        for _, e in ipairs(a.active) do
            if not launched[e] then
                assert(e.time - a.time >= 0.75)
                launched[e] = true
            end
            if e.shots then
                assert(#e.shots <= D.caps[a.level])
            end
        end
    end
    assert(pairsSeen > 0 and a.director.style == "camping")
    assert(not previous or previous == a.score.points)
    previous = a.score.points
    assert(a.score.maximum >= 5)
    local start = Memory.retry(a.memory, 44)
    local b = M.new(c, start, 60, true, a.memory)
    assert(start == 36 and b.level == 4 and #b.director.samples == 0)
    assert(b.score.points == a.memory.snapshots[36].points and b.score.points < a.score.points)
end
local a = M.new(c, 0, 60)
a.director.vy = 220
for _, kind in ipairs({ "fan", "pulse", "cross", "predict" }) do
    local slot = {}
    local item = { time = 2, slot = slot }
    local e = Shots.new(a, item, kind, 4, 0.9, M.value)
    local h = M.shape(c, e, 2.4)
    local b = e.shots[1]
    local x, y = b.x + b.dx * h.distance, b.y + b.dy * h.distance
    assert(M.danger(kind, h, x, y, 7))
    local distance = h.distance
    a.player.y = 100
    assert(M.shape(c, e, 2.4).distance == distance)
    slot.paths = e.shots
    assert(Shots.new(a, item, kind, 5, 0.9, M.value).shots == slot.paths)
end
local e = { shots = { { x = 0, y = 0, dx = 1, dy = 0 } }, grazed = {} }
a.player = { x = 100, y = 20 }
for _, d in ipairs({ 100, 110, 140, 100, 150 }) do
    Shots.graze(a, e, { distance = d })
end
assert(a.score.points == 25 and a.score.grazes == 1)
a.player.y = 0
e.grazed = {}
for _, d in ipairs({ 80, 100, 140 }) do
    Shots.graze(a, e, { distance = d })
end
assert(a.score.points == 25)
for _ = 1, 45 do
    Score.complete(a.score, {})
end
assert(a.score.mult == 5 and a.score.maximum == 45)
Score.hit(a.score)
assert(a.score.streak == 0 and a.score.mult == 1)
local r = { chart = c, start = 0 }
local track = { audioId = "song" }
local key = Score.key(track, r)
r.full = true
assert(key ~= Score.key(track, r))
r.full, r.start = false, 1
assert(key ~= Score.key(track, r))
local d = M.new(c, 0, 60)
for i = 0, 15 do
    d.player.x = 300 + i * 30
    d.time = i * 0.1
    D.observe(d)
end
assert(d.director.style == "right drift")
local _, choice, _, strong = D.choose(d, { time = 12, kind = "gate" }, 3, 0.8, M.value)
assert(choice == "predict" and strong)
d.memory.hits = 2
d.time = 1.7
D.observe(d)
assert(d.director.recovery)
local _, _, _, combined = D.choose(d, { time = 12, kind = "gate" }, 4, 0.9, M.value)
assert(not combined)
print("PASS: run levels, locked shots, memory, adaptive choices, scoring and rollback")
