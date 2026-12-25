package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local json = require("vendor.json")
local function synthetic()
    local f = { energy = {}, pitch = {}, bass = {}, kick = {}, timbre = {} }
    for i = 1, 1501 do
        f.energy[i] = 0.6
        f.pitch[i] = 0.5 + 0.35 * math.sin(i / 41)
        f.bass[i] = 0.5
        f.kick[i] = i % 12 == 1 and 1 or 0
        f.timbre[i] = 0.7
    end
    local events = {}
    for i, k in ipairs({ "gate", "ring", "tiles", "flow", "beam" }) do
        events[i] = { kind = k, time = i * 5, phrase = i }
    end
    return M.prepare({ features = f, fps = 25, duration = 60, gameplayEvents = events })
end
for _, fps in ipairs({ 30, 60, 144 }) do
    local c = synthetic()
    local a = M.new(c, 0, 60)
    local seen = {}
    for i = 1, 30 * fps do
        M.update(a, i / fps, 0, 0)
        for _, e in ipairs(a.active) do
            if not seen[e.kind] then
                assert(e.time - a.time >= 0.75)
                seen[e.kind] = true
            end
        end
    end
    for _, e in ipairs(c.gameplayEvents) do
        assert(seen[e.kind], e.kind)
    end
    assert(a.hp < 5)
end
local c = synthetic()
for i = 126, 160 do
    c.features.energy[i] = 0
end
M.prepare(c)
local a = M.new(c, 0, 60)
M.update(a, 5.5, 1, 1)
assert(a.silent and a.hp == 5 and a.player.x == 1208 and a.player.y == 640)
assert(M.danger("gate", { x = 640, y = 360, gap = 100 }, 640, 120, 7))
assert(not M.danger("gate", { x = 640, y = 360, gap = 100 }, 640, 360, 7))
assert(M.danger("beam", { angle = 0 }, 640, 360, 7))
assert(not M.danger("ring", { r = 200, angle = 0, arc = 0.7 }, 840, 360, 7))

local function run(chart, bot)
    local game = M.new(chart, chart.selectedStart, chart.duration)
    local hits = 0
    while game.time < game.finish and game.hp > 0 do
        local dx, dy = 0, 0
        if bot then
            local p = game.player
            local best = -math.huge
            for i = -1, 7 do
                local x, y = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
                if i == -1 then
                    x, y = 0, 0
                end
                local score = 0
                for j = 1, 9 do
                    local dt = j * 0.1
                    local u, v = p.x + x * 430 * dt, p.y + y * 430 * dt
                    if u < 72 or u > 1208 or v < 80 or v > 640 then
                        score = score - 10
                    end
                    u, v = math.max(72, math.min(1208, u)), math.max(80, math.min(640, v))
                    score = score - (math.abs(u - 640) + math.abs(v - 360)) * 0.0001
                    for _, e in ipairs(game.active) do
                        local t = game.time + dt
                        if bot == "guided" and (e.kind == "gate" or e.kind == "flow") and t <= e.stop then
                            local cue = M.shape(chart, e, math.max(e.time, t))
                            -- Follow the visible opening instead of waiting for an imminent hit.
                            score = score - math.abs(v - cue.y) * 0.002 / j
                        end
                        if
                            t >= e.time
                            and t < e.stop
                            and M.danger(e.kind, M.shape(chart, e, t), u, v, 24)
                        then
                            score = score - 100 / j
                        end
                    end
                end
                if score > best then
                    best, dx, dy = score, x, y
                end
            end
        end
        M.update(game, game.time + 0.1, dx, dy)
        hits = 5 - game.hp
    end
    return hits
end
local path =
    "src/game/assets/mr-a158b245353a356e53a50096680d8fa0bbae503a36859ab0cc05699fa5a114e0-htdemucs-1.json"
local function check(file)
    local f = assert(io.open(file))
    local chart = M.prepare(json.decode(f:read("*a")))
    f:close()
    local still, reactive, moving = run(chart, false), run(chart, true), run(chart, "guided")
    print(file, chart.selectedStart, still, reactive, moving)
    assert(still > 0 and moving < 5)
end
check(path)
check("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json")
for _, argPath in ipairs(arg) do
    check(argPath)
end
print("PASS: Music Run geometry, clocks, warnings, silence and movement")

-- The same musical identity can return with new timestamps and different
-- proposed attacks. Geometry stays local to the attempt, even across retries.
local Memory = require("music_run.memory")
for _, fps in ipairs({ 30, 60, 144 }) do
    local c = synthetic()
    c.sections = {
        { time = 0, phrase = 2 },
        { time = 8, phrase = 3 },
        { time = 16, phrase = 2 },
        {
            time = 34,
            phrase = 2,
        },
    }
    c.gameplayEvents = {
        { time = 2, kind = "gate", phrase = 2 },
        { time = 18.4, kind = "tiles", phrase = 2 },
        { time = 36, kind = "beam", phrase = 2 },
    }
    local a = M.new(c, 0, 60, true)
    local m = a.memory
    assert(#m.checkpoints == 3 and m.checkpoints[2] == 16)
    local gates = {}
    for frame = 1, 37 * fps do
        M.update(a, frame / fps, 0, 0)
        for _, e in ipairs(a.active) do
            gates[e.time] = e
        end
    end
    local one, two, three = gates[2], gates[18.4], gates[36]
    assert(two.kind == "gate" and three.kind == "gate" and one.flip == two.flip)
    assert(M.shape(c, one, 2).y == M.shape(c, two, 18.4).y)
    assert(math.abs(three.offset / one.offset - 0.92) < 0.001)
    assert(c.gameplayEvents[2].kind == "tiles")
    local hits = m.hits
    local resume = Memory.retry(m, a.time)
    a = M.new(c, resume, 60, true, m)
    assert(resume == 34 and a.hp == 5 and #a.active == 0 and m.retries == 1 and m.hits == hits)
    M.update(a, 60, 0, 0)
    assert(a.time == 60 and m.clean <= 4)
end
local plain = synthetic()
local full = M.new(plain, 0, 85, true)
assert(full.finish == 85 and full.memory.checkpoints[5] == 80)
assert(M.new(plain, 0, 85).finish == 60)
local stats = full.memory
Memory.advance(stats, 20, false)
Memory.advance(stats, 23, true)
assert(Memory.retry(stats, 24) == 20)
Memory.advance(stats, 85, false)
assert(stats.hits == 1 and stats.clean == 4)
print("PASS: Musical Memory, section stats and checkpoints")
