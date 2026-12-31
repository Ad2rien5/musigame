-- The rules of a run: where shots hurt, what silence does, how a run is remembered.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Memory = require("music_run.memory")
local json = require("vendor.json")
local pilot = require("music_run.pilot")
local function chart(id, change)
    local f = assert(io.open("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
    local c = json.decode(f:read("*a"))
    f:close()
    c.mode = "normal"
    if change then
        change(c)
    end
    return M.compile(c)
end
local songs = {
    "db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5",
    "a158b245353a356e53a50096680d8fa0bbae503a36859ab0cc05699fa5a114e0",
}

-- The indexed and the plain collision test agree on the same field.
local h = { distance = 0, clock = 0, shots = {} }
for i = 1, 200 do
    h.shots[i] = { x = i * 773 % 1152 + 64, y = i * 173 % 576 + 72, dx = 0, dy = 0 }
end
for x = 72, 1208, 17 do
    for y = 80, 640, 19 do
        local pad = (x + y) % 33
        local expected = false
        for _, b in ipairs(h.shots) do
            if Shots.distance(h, b, x, y) < (pad + 7) ^ 2 then
                expected = true
                break
            end
        end
        assert(Shots.danger(h, x, y, pad) == expected)
    end
end
assert(h.grid)

-- A shot pays once when it leaves the ring, and one that touched the ship never pays.
do
    local a = { time = 5, immune = 0, player = { x = 100, y = 25 }, score = Score.reset() }
    a.chart = { mode = "normal", plan = { beats = {} } }
    local e = { shots = { { x = 0, y = 0, dx = 1, dy = 0 } }, grazed = {} }
    for _, d in ipairs({ 100, 110, 140, 100, 150 }) do
        assert(not Shots.graze(a, e, { distance = d, clock = 0, shots = e.shots }))
    end
    assert(a.score.points == 25 and a.score.grazes == 1)
    a.player.y, e.grazed = 0, {}
    local touched = 0
    for _, d in ipairs({ 80, 100, 140 }) do
        touched = touched + (Shots.graze(a, e, { distance = d, clock = 0, shots = e.shots }) and 1 or 0)
    end
    assert(a.score.points == 25 and touched == 1)
end

-- Series raise the multiplier, one hit ends them.
do
    local s = Score.reset()
    for _ = 1, 45 do
        Score.complete(s, {})
    end
    assert(s.mult == 5 and s.maximum == 45)
    Score.hit(s)
    assert(s.streak == 0 and s.mult == 1)
    local r = { chart = { mode = "normal" }, start = 0 }
    local key = Score.key({ audioId = "song" }, r)
    r.start = 1
    assert(key ~= Score.key({ audioId = "song" }, r))
    r.start, r.chart.mode = 0, "hell"
    assert(key ~= Score.key({ audioId = "song" }, r))
end

-- A faster beat makes a faster song.
do
    local f = { energy = {}, bass = {} }
    for i = 1, 301 do
        f.energy[i], f.bass[i] = 0.6, 0.5
    end
    local beats = { 0, 0.6, 1.2, 1.8, 2.4, 2.8, 3.2, 3.6, 4, 4.4, 4.8, 5.2, 5.6, 6 }
    local c = M.prepare({ fps = 25, confidence = 0.8, beats = beats, features = f })
    assert(M.value(c, "tempo", 4) > M.value(c, "tempo", 1.9))
end

-- Who does nothing is hit, who reacts is hit less, on songs of different kinds.
for _, id in ipairs(songs) do
    local c = chart(id)
    local _, idle = pilot(c, false, { x = 640, y = 360, delay = 0.1, endless = true })
    local _, awake = pilot(c, "human", { x = 640, y = 360, delay = 0.14, endless = true })
    assert(idle.memory.hits > 3 and awake.memory.hits < 0.5 * idle.memory.hits, "moving does not help")
    print(id:sub(1, 6), "hits still " .. idle.memory.hits, "moving " .. awake.memory.hits)
end

-- A silent stretch stops the world and hurts nobody.
do
    local from, to = 60, 63
    local c = chart(songs[1], function(c)
        for i = from * 25 + 1, to * 25 do
            c.features.energy[i] = 0
        end
    end)
    local a = M.new(c, c.plan.start, c.duration)
    a.immune = from + 0.1
    M.update(a, from + 0.1, 0, 0)
    local hits, clock = a.memory.hits, M.value(c, "flowClock", from + 0.5)
    M.update(a, to - 0.2, 1, 1)
    assert(a.silent and a.frozen and a.memory.hits == hits)
    -- The player may still move, as far as the walls of the room.
    local w, h = require("music_run.chamber").at(c.plan, a.time)
    assert(a.player.x > 640 + w - 60 and a.player.y > 360 + h - 60)
    assert(clock)
end

-- A lost run goes on from its last checkpoint, with the points it had there.
do
    local c = chart(songs[1])
    local a = M.new(c, c.plan.start, c.duration)
    local m, points = a.memory, nil
    assert(#m.checkpoints >= 2)
    local second = m.checkpoints[2]
    while a.time < second + 6 do
        a.immune = 1e9
        M.update(a, a.time + 0.05, math.cos(a.time), 0)
        if not points and a.time >= second then
            points = m.snapshots[second].points
        end
    end
    local start = Memory.retry(m, a.time)
    assert(start == second and m.retries == 1)
    local b = M.new(c, start, c.duration, m)
    assert(b.hp == 6 and #b.active == 0 and b.time == start and b.score.points == points)
end
do
    local m = { parts = {}, checkpoints = { 0, 20 }, index = 1, clean = 0, hits = 0, retries = 0 }
    for i = 1, 5 do
        m.parts[i] = { time = (i - 1) * 17, stop = i * 17 }
    end
    Memory.advance(m, 20, false)
    Memory.advance(m, 23, true)
    assert(Memory.retry(m, 24) == 20)
    Memory.advance(m, 85, false)
    assert(m.hits == 1 and m.clean == 4)
end
print("PASS: collision, close passes, score, silence, movement and checkpoints")
