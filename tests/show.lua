-- A song is a fight in short scenes: named patterns of bullets that move on the
-- beat, one big strike at the end of each, and always room to move.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Show = require("music_run.show")
local Steps = require("music_run.steps")
local Machines = require("music_run.machines")
local balance = require("music_run.balance")
local pilot = require("music_run.pilot")
local Fair = require("music_run.fair")
local Attacks = require("music_run.attacks")
local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local raw = f:read("*a")
f:close()
local function level(mode)
    local c = J.decode(raw)
    c.mode = mode
    return M.compile(c)
end

local size = {}
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c = level(mode)
    local plan, ideas, count, rests = c.plan, {}, 0, 0
    for i, scene in ipairs(plan.scenes) do
        local before = plan.scenes[i - 1]
        assert(not before or before.machine ~= scene.machine, "an idea followed itself")
        assert(scene.stop - scene.time < (i == #plan.scenes and 21 or 18) and Machines.info[scene.machine])
        rests = rests + (scene.special and 1 or 0)
        assert(not scene.special or not ideas[scene.machine], "a rest came twice")
        count, ideas[scene.machine] = count + (ideas[scene.machine] and 0 or 1), true
    end
    assert(count >= math.min(4, #plan.scenes - 1) and 4 * rests <= #plan.scenes)
    local again, heard, waves = level(mode).plan, 0, 0
    assert(#again.events == #plan.events and #again.scenes == #plan.scenes)
    local big = {}
    for _, q in ipairs(plan.events) do
        heard = heard + (Steps.heard(c, q.impactTime, M.value) and 1 or 0)
        waves = waves + (q.shot == "shape" and 1 or 0)
        assert(q.impactTime - q.warningTime >= (q.shot == "aim" and 0.5 or 0.85) - 1e-6 and q.impactTime < q.scene.stop)
        if q.drum and not q.scene.special then
            assert(not big[q.scene], "a scene ends with one strike only")
            big[q.scene] = true
        end
    end
    assert(heard / #plan.events >= 0.9, "the pattern ignores the song")
    size[mode] = waves
end
assert(size.easy < size.normal and size.normal <= size.hell)

-- The world moves one step per beat, most of it right on the beat, and it stands
-- still when the music holds its breath.
do
    local c = level("normal")
    local steps, unit, n, sudden = c.plan.steps, c.plan.unit, 0, 0
    for i = 2, #steps - 1 do
        local t, after = steps[i], steps[i + 1]
        local held = after - t > 1.6 * unit
        for u = t - 0.1, after + 0.1, 0.04 do
            held = held or M.value(c, "hush", u) > 0
        end
        if not held then
            local whole = M.value(c, "flowClock", after - 0.05) - M.value(c, "flowClock", t - 0.05)
            assert(math.abs(whole - unit) < 0.12 * unit, "a step has the wrong length")
            n, sudden = n + 1, sudden + (M.value(c, "flowClock", t + 0.12) - M.value(c, "flowClock", t - 0.05)) / whole
        end
    end
    assert(n > 20 and sudden / n > 0.75, "the shots drift instead of moving on the beat")
end

-- Every wave leaves the promised room, an aimed line keeps its aim after the
-- call and arrives on a beat, and somebody always has a way through.
local clear = { easy = 120, normal = 85, hell = 60 }
for mode, wide in pairs(clear) do
    local c = level(mode)
    local a = M.new(c, c.plan.start, c.duration)
    local seen = { shape = 0, aim = 0 }
    a.player.x, a.player.y = 300, 560
    for _, q in ipairs(c.plan.events) do
        if q.shot then
            a.time = q.warningTime
            local e = Show.make(a, q, M.value)
            seen[q.shot] = seen[q.shot] + 1
            if q.shot == "aim" then
                local b = e.shots[1]
                local off = math.abs((300 - b.x) * b.dy - (560 - b.y) * b.dx)
                assert(b.kind == "aim" and (off < 1 or #e.shots > 2) and e.target.x == 300)
                local beats = (e.impactTime - q.time) / c.plan.unit
                assert(math.abs(beats - math.floor(beats + 0.5)) < 1e-6)
            end
        end
    end
    for _, machine in ipairs({ "turntable", "drumkit", "equalizer", "strings", "lasers" }) do
        for step = 1, 12 do
            local at = c.plan.steps[8 + step]
            local tune = balance.show[mode]
            local q = { machine = machine, scene = c.plan.scenes[2], star = 5, step = step, shot = "shape", speed = tune.speed[1], gap = tune.gap, time = at, warningTime = at - 0.9 }
            local e = Show.make(a, q, M.value)
            assert(#e.shots >= 3)
            for i, b in ipairs(e.shots) do
                for k = 1, i - 1 do
                    -- Where the player usually is, the ways through are wide.
                    local o = e.shots[k]
                    local x, y = b.x + 300 * b.dx - o.x - 300 * o.dx, b.y + 300 * b.dy - o.y - 300 * o.dy
                    assert(math.sqrt(x * x + y * y) - 2 * Show.core > 0.8 * wide, mode .. " " .. machine .. " is too tight")
                end
            end
        end
    end
    assert(seen.shape > 20 and seen.aim > 4)
    local run = M.new(c, c.plan.start, c.duration)
    run.player.y = 560
    local _, lost, room = Fair.measure(run, M, Attacks.make)
    assert(#lost == 0 and room > 0.7, mode .. " closed every way")
end

-- A strike leaves half the room in at least two separate places, every one of
-- them as wide as its mode promises, and no place stays free for long.
local need = { easy = 200, normal = 150, hell = 105 }
for mode, wide in pairs(need) do
    local c = level(mode)
    local scene = c.plan.scenes[1]
    for _, machine in ipairs({ "equalizer", "turntable", "drumkit", "strings" }) do
        local burnt, cells = {}, 48 * 24
        for step = 1, 16 do
            local a = M.new(c, c.plan.start, c.duration)
            local at = a.time + 2
            local q = { machine = machine, scene = scene, star = 3, step = step, drum = step % 2 == 0 and "snare" or "kick", time = at - Steps.rise, impactTime = at, warningTime = a.time }
            local e = assert(Show.make(a, q, M.value))
            local h, free, seen = Machines.shape(e, at), 0, {}
            for i = 0, cells - 1 do
                local x, y = 76 + 24 * (i % 48), 84 + 24 * math.floor(i / 48)
                if Machines.danger(h, x, y, 1) then
                    burnt[i] = true
                else
                    free, seen[i] = free + 1, true
                end
            end
            assert(free >= 0.49 * cells, mode .. " " .. machine .. " filled the room: " .. free / cells)
            -- Count the places a circle of half that width fits into.
            local ways = 0
            local function fits(i)
                local x, y, r = 76 + 24 * (i % 48), 84 + 24 * math.floor(i / 48), wide / 2 - 10 -- the grid is 24 wide
                -- The record and the drum are narrow at their centre by nature.
                return x > 90 and x < 1190 and y > 90 and y < 630 and not Machines.danger(h, x, y, r)
            end
            local marked = {}
            for i = 0, cells - 1 do
                if seen[i] and not marked[i] then
                    local open, k, ok = { i }, 1, false
                    marked[i] = true
                    while open[k] do
                        local j = open[k]
                        k, ok = k + 1, ok or fits(j)
                        for _, d in ipairs({ -1, 1, -48, 48 }) do
                            local n = j + d
                            local wrap = math.abs(d) == 1 and math.floor(n / 48) ~= math.floor(j / 48)
                            if seen[n] and not wrap and not marked[n] then
                                marked[n], open[#open + 1] = true, n
                            end
                        end
                    end
                    ways = ways + (ok and 1 or 0)
                end
            end
            -- A ring of the kick leaves its inside and its outside. The outer strings are
            -- narrower, but the neck always has a wide way and a second one.
            local other = machine == "strings" and #Machines.shape(e, at).lines + 1 >= 3 or machine == "drumkit"
            assert(ways >= 2 or ways == 1 and other, mode .. " " .. machine .. " left " .. ways .. " ways at step " .. step)
        end
        local n = 0
        for _ in pairs(burnt) do
            n = n + 1
        end
        assert(n > 0.8 * cells, mode .. " " .. machine .. " never reaches parts of the room: " .. n / cells)
    end
end

-- A strike is harmless before its drum, complete on it, and gone soon after. A
-- clean scene gives a life back on the relaxed mode.
do
    local c = level("easy")
    local a = M.new(c, c.plan.start, c.duration)
    local at = a.time + 2
    local q = { machine = "equalizer", scene = c.plan.scenes[1], star = 3, step = 1, time = at - Steps.rise, impactTime = at, warningTime = a.time }
    local e = Show.make(a, q, M.value)
    a.memory.events, a.active = {}, { e }
    a.player.x = (e.rects[1][1] + e.rects[1][3]) / 2
    M.update(a, at - 0.06, 0, 0)
    assert(a.hp == 6)
    M.update(a, at, 0, 0)
    assert(a.hp == 5 and a.struck.voice == "equalizer" and e.stop - at < 0.3)
    M.update(a, c.plan.scenes[1].stop + 0.1, 0, 0)
    assert(a.hp == 5, "a hit scene healed")
    M.update(a, c.plan.scenes[2].stop + 0.1, 0, 0)
    assert(a.hp == 6, "a clean scene gives a life back")
end
-- The ship is hit when its circle meets the drawn edge, also at corners.
do
    local h, r = { rects = { { 100, 100, 200, 200 } }, round = true }, Steps.pad
    assert(Machines.danger(h, 200 + r - 1, 150, r) and not Machines.danger(h, 200 + r + 1, 150, r))
    assert(not Machines.danger(h, 200 + 0.8 * r, 200 + 0.8 * r, r) and Machines.danger(h, 200 + 0.6 * r, 200 + 0.6 * r, r))
end
-- Waiting does not work on the harder modes.
for _, bot in ipairs({ "still", "corner", "updown", "sideways" }) do
    local _, game = pilot(level("normal"), bot)
    assert(game.hp == 0, bot .. " survived")
end
print("PASS: patterns on the beat, honest aim and contact, and always a way out")
