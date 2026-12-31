-- A song is a fight in short scenes: named patterns of bullets that move on the
-- beat, one big strike at the end of each, and always room to move.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Show = require("music_run.show")
local Steps = require("music_run.steps")
local Machines = require("music_run.machines")
local balance = require("music_run.balance")
local Signature = require("music_run.signature")
local pilot = require("music_run.pilot")
local Fair = require("music_run.fair")
local Attacks = require("music_run.attacks")
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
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
        assert(
            not before or before.machine ~= scene.machine or scene.machine == "own",
            "an idea followed itself"
        )
        assert(scene.stop - scene.time < 50 and Machines.info[scene.machine])
        rests = rests + (scene.special and 1 or 0)
        assert(not scene.special or not ideas[scene.machine], "a rest came twice")
        -- The two themes of the song are two ideas.
        local idea = scene.theme or scene.machine
        count, ideas[idea] = count + (ideas[idea] and 0 or 1), true
    end
    assert(count >= math.min(4, #plan.scenes - 2) and 4 * rests <= #plan.scenes)
    local again, heard, waves = level(mode).plan, 0, 0
    assert(#again.events == #plan.events and #again.scenes == #plan.scenes)
    local big = {}
    for _, q in ipairs(plan.events) do
        heard = heard + (Steps.heard(c, q.impactTime, M.value) and 1 or 0)
        waves = waves + ((q.shot == "shape" or q.shot == "sign") and 1 or 0)
        assert(q.impactTime - q.warningTime >= 0.85 - 1e-6 and q.impactTime < q.scene.stop)
        if q.drum and not q.scene.special then
            -- One in the middle of a long scene, one at its end.
            big[q.scene] = big[q.scene] or {}
            table.insert(big[q.scene], q.impactTime)
        end
    end
    for scene, list in pairs(big) do
        table.sort(list)
        assert(#list <= 2 and (#list < 2 or list[2] - list[1] > 5), "big strikes crowd a scene")
        assert(#list < 2 or scene.stop - scene.time >= balance.scene.least)
    end
    -- An attack stays long enough to be learned, and it always has something new to show.
    local held, attacks = 0, 0
    for _, scene in ipairs(plan.scenes) do
        if not scene.special then
            held, attacks = held + scene.stop - scene.time, attacks + 1
            if scene.stop - scene.time >= balance.scene.least then
                assert(#scene.parts >= 2, "a long scene repeats itself")
            end
            local last
            for _, q in ipairs(scene.shapes) do
                local m = plan.moment
                last = m and m.scene == scene and q.time >= m.to and math.max(last or 0, m.to) or last
                assert(not last or q.time - last < 7, "the pattern falls silent")
                last = q.time
            end
        end
    end
    assert(held / attacks >= balance.scene.least, "the attacks change too often")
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
            n, sudden =
                n + 1,
                sudden + (M.value(c, "flowClock", t + 0.12) - M.value(c, "flowClock", t - 0.05)) / whole
        end
    end
    assert(n > 20 and sudden / n > 0.75, "the shots drift instead of moving on the beat")
end

-- The melody steers every pattern: up is one way and down the other. It never pushes
-- the ways out further than the ship can follow with ease.
do
    local c = level("normal")
    local plan, same, n = c.plan, 0, 0
    local function tune(t)
        local sum = 0
        for k = -4, 4 do
            sum = sum + M.value(c, "pitch", t + 0.05 * k)
        end
        return sum / 9
    end
    for t = plan.start, plan.finish - plan.beat, 0.1 do
        local far = M.value(c, "lead", t + plan.beat) - M.value(c, "lead", t)
        assert(math.abs(far) <= balance.story.slide + 1, "the melody tears the ways out away")
        local rise = tune(t + 0.2) - tune(t - 0.2)
        if M.value(c, "voice", t) > 0.5 and math.abs(rise) > 0.05 then
            n, same = n + 1, same + (rise * M.value(c, "turn", t) > 0 and 1 or 0)
        end
    end
    assert(n > 20 and same / n > 0.8, "the pattern ignores the melody: " .. same / n)
end

-- A scene changes its pattern at bar lines, a returning one starts further on, the
-- chorus is faster, and after every blow the song signs its name once.
do
    local c = level("normal")
    local signs, speed, blasts, last = 0, { chorus = { 0, 0 }, verse = { 0, 0 } }, 0, {}
    for _, q in ipairs(c.plan.events) do
        if q.moment then
            -- The great moment comes once, at the peak, and the pattern makes room.
            local m = c.plan.moment
            assert(q.scene == m.scene and q.shot == "sign" and q.time == m.times[q.moment])
            for _, x in ipairs(q.scene.shapes) do
                assert(x.time <= m.from - 1.2 or x.time >= m.to, "the pattern talks over the great moment")
            end
        elseif q.shot == "sign" then
            signs = signs + 1
            assert(q.scene.blast and q.time - q.scene.time < 2.5 and (q.debut == (signs == 1)))
        elseif q.shot == "shape" then
            assert(q.level >= (last[q.scene] or q.level) and q.level <= 4)
            assert(q.hint or not q.turned or q.level > (last[q.scene] or 0), "a change without a new part")
            last[q.scene] = q.level
            local z = speed[q.scene.style.name == "chorus" and "chorus" or "verse"]
            z[1], z[2] = z[1] + q.speed, z[2] + 1
        end
    end
    for _, scene in ipairs(c.plan.scenes) do
        blasts = blasts + (scene.blast and 1 or 0)
        if scene.parts then
            local back = scene.visit > 1 and scene.style.name ~= "chorus"
            for i, part in ipairs(scene.parts) do
                assert(part.level == i + (back and 1 or 0), "a part changes more than one thing")
            end
        end
    end
    assert(signs == blasts and signs > 0, "a blow without the figure of the song")
    if speed.chorus[2] > 0 then
        local ratio = speed.chorus[1] / speed.chorus[2] / (speed.verse[1] / speed.verse[2])
        assert(ratio > 1.1 and ratio < 1.25, "the chorus does not open up: " .. ratio)
    end
end

-- Every wave leaves the promised room, and somebody always has a way through, also
-- when the machine closes the place of the player again and again.
local clear = { easy = 120, normal = 85, hell = 60 }
for mode, wide in pairs(clear) do
    local c = level(mode)
    local a = M.new(c, c.plan.start, c.duration)
    local seen = { shape = 0, guess = 0, sign = 0, sung = 0 }
    a.player.x, a.player.y = 300, 560
    for _, q in ipairs(c.plan.events) do
        if q.shot then
            a.time = q.warningTime
            seen[q.shot] = seen[q.shot] + 1
            assert(#Attacks.make(a, q, M.value) > 0 or q.shot == "guess")
        end
    end
    for _, machine in ipairs({ "turntable", "drumkit", "equalizer", "strings", "lasers" }) do
        for try = 1, 48 do
            local step, part = 1 + (try - 1) % 12, 1 + math.floor((try - 1) / 12)
            local at = c.plan.steps[8 + try]
            local tune = balance.show[mode]
            local q = {
                machine = machine,
                scene = c.plan.scenes[2],
                star = 5,
                step = step,
                shot = "shape",
                speed = tune.speed[1],
                gap = tune.gap,
                level = part,
                time = at,
                warningTime = at - 0.9,
            }
            local e = Show.make(a, q, M.value)
            assert(#e.shots >= 3)
            for i, b in ipairs(e.shots) do
                for k = 1, i - 1 do
                    -- Where the player usually is, the ways through are wide.
                    local o = e.shots[k]
                    local x, y = b.x + 300 * b.dx - o.x - 300 * o.dx, b.y + 300 * b.dy - o.y - 300 * o.dy
                    -- Shots of one stroke stay together, the way lies between strokes.
                    local apart = math.sqrt(x * x + y * y)
                    assert(
                        apart < 62 or apart - 2 * Show.core > 0.8 * wide,
                        mode .. " " .. machine .. " is too tight"
                    )
                end
            end
        end
    end
    -- Every family of figures keeps wide ways out between its arms.
    for _, family in ipairs({ "flower", "spiral", "wheel", "wave", "weave" }) do
        local mark = c.plan.signature
        local was = { mark.family, mark.spokes, mark.name }
        mark.family = family
        local gap = balance.show[mode].gap
        Signature.thin(mark, (gap + 16) / 250)
        local q = {
            machine = "strings",
            scene = c.plan.scenes[2],
            star = 5,
            step = 1,
            shot = "sign",
            speed = 120,
            gap = gap,
            time = c.plan.steps[9],
            warningTime = c.plan.steps[9] - 0.9,
        }
        local e, open = Show.make(a, q, M.value), 0
        local angles = {}
        for _, b in ipairs(e.shots) do
            -- The ways of a spiral curl along with it, so its first ring tells.
            if family ~= "spiral" or not b.from then
                angles[#angles + 1] = math.atan2 and math.atan2(b.dy, b.dx) or math.atan(b.dy, b.dx)
            end
        end
        table.sort(angles)
        for i, u in ipairs(angles) do
            local after = angles[i + 1] or angles[1] + 2 * math.pi
            open = open + (250 * (after - u) - 16 > 0.8 * wide and 1 or 0)
        end
        assert(#e.shots >= 15 and #e.shots < 130 and open >= 3, mode .. " " .. family .. " closes the room")
        mark.family, mark.spokes, mark.name = was[1], was[2], was[3]
    end
    assert(seen.shape > 15 and seen.guess > 0, mode .. " " .. seen.shape .. " " .. seen.guess)
    local run = M.new(c, c.plan.start, c.duration)
    run.player.y = 560
    local _, lost, room = Fair.measure(run, M, Attacks.make)
    assert(#lost == 0 and room > 0.7, mode .. " closed every way")
    for _, at in ipairs({ { 640, 360 }, { 200, 560 }, { 1100, 200 } }) do
        run = M.new(c, c.plan.start, c.duration)
        run.player.x, run.player.y, run.guesses = at[1], at[2], true
        local _, closed, open = Fair.measure(run, M, Attacks.make)
        assert(#closed == 0 and open > 0.65, mode .. " closed every way with its guesses")
    end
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
            local q = {
                machine = machine,
                scene = scene,
                star = 3,
                step = step,
                drum = step % 2 == 0 and "snare" or "kick",
                time = at - Steps.rise,
                impactTime = at,
                warningTime = a.time,
            }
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
            local other = machine == "strings" and #Machines.shape(e, at).lines + 1 >= 3
                or machine == "drumkit"
            assert(
                ways >= 2 or ways == 1 and other,
                mode .. " " .. machine .. " left " .. ways .. " ways at step " .. step
            )
        end
        local n = 0
        for _ in pairs(burnt) do
            n = n + 1
        end
        assert(n > 0.8 * cells, mode .. " " .. machine .. " never reaches parts of the room: " .. n / cells)
    end
end

-- A strike is harmless before its drum, complete on it, and gone soon after. A
-- clean stretch gives a life back on the relaxed mode.
do
    local c = level("easy")
    local a = M.new(c, c.plan.start, c.duration)
    local at = a.time + 2
    local q = {
        machine = "equalizer",
        scene = c.plan.scenes[1],
        star = 3,
        step = 1,
        time = at - Steps.rise,
        impactTime = at,
        warningTime = a.time,
    }
    local e = Show.make(a, q, M.value)
    a.memory.events, a.active = {}, { e }
    a.player.x = (e.rects[1][1] + e.rects[1][3]) / 2
    M.update(a, at - 0.06, 0, 0)
    assert(a.hp == 6)
    M.update(a, at, 0, 0)
    assert(a.hp == 5 and a.struck.voice == "equalizer" and e.stop - at < 0.3)
    M.update(a, at + balance.duel.stretch.easy - 1, 0, 0)
    assert(a.hp == 5, "a life came back too early")
    M.update(a, at + balance.duel.stretch.easy + 5, 0, 0)
    assert(a.hp == 6, "a clean stretch gives a life back")
end
-- The ship is hit when its circle meets the drawn edge, also at corners.
do
    local h, r = { rects = { { 100, 100, 200, 200 } }, round = true }, Steps.pad
    assert(Machines.danger(h, 200 + r - 1, 150, r) and not Machines.danger(h, 200 + r + 1, 150, r))
    assert(
        not Machines.danger(h, 200 + 0.8 * r, 200 + 0.8 * r, r)
            and Machines.danger(h, 200 + 0.6 * r, 200 + 0.6 * r, r)
    )
end
-- Waiting costs half of the lives even in this song of a minute.
for _, bot in ipairs({ "still", "corner", "updown", "sideways" }) do
    local _, game = pilot(level("normal"), bot)
    assert(game.hp <= 3, bot .. " survived with " .. game.hp)
end
print("PASS: patterns on the beat, honest aim and contact, and always a way out")
