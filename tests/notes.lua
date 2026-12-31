-- The waves of a scene play the notes of its instrument, and the drop is never empty.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Groove = require("music_run.groove")
local Show = require("music_run.show")
local balance = require("music_run.balance")
local function read(id)
    local pipe = assert(io.open("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
    local raw = pipe:read("*a")
    pipe:close()
    return raw
end
-- Cloud Dancer. It has drums, bass, a melody, a voice and a drop.
local raw = read("0f01d1cb1082ed2013121852fd2f565f3fb2194cff7c741c829226b22d91aae2")
local function level(mode, change)
    local c = J.decode(raw)
    c.mode = mode or "normal"
    if change then
        change(c)
    end
    return M.compile(c)
end

-- A quiet voice hands over to the melody, a missing one too. Without any sound
-- and in a quick estimate nobody has a part.
do
    local loud = { vocals = 0.5, other = 0.5, bass = 0 }
    local function v(_, key)
        return loud[key]
    end
    local scene = { time = 0, stop = 8 }
    assert(Groove.lead({}, scene, "vocals", v) == "vocals")
    loud.vocals = 0.1
    assert(Groove.lead({}, scene, "vocals", v) == "other")
    assert(Groove.lead({}, scene, "bass", v) == nil)
    assert(Groove.lead({ basic = true }, scene, "other", v) == nil)
end

-- Only what sounds is a note, and a note that returns in every bar weighs more.
do
    local steps, bars = {}, {}
    for i = 0, 16 do
        steps[#steps + 1] = i / 2
    end
    for b = 0, 3 do
        bars[#bars + 1] = { time = 2 * b, stop = 2 * b + 2 }
    end
    -- One note on every bar line, and a single one in the third bar.
    local function v(_, _, t)
        local near = math.abs(t - 5.25) < 0.1 and 5.25 or 2 * math.floor(t / 2 + 0.5)
        return t >= near - 0.01 and t < near + 0.1 and 0.8 or 0
    end
    local notes = Groove.part({}, { steps = steps, unit = 0.5 }, { time = 0, stop = 8, bars = bars }, v, "x")
    assert(#notes == 5, #notes)
    local single = notes[4]
    assert(single.time == 5.25 and notes[1].weight > single.weight)
end

local function starts(c, key, from, to)
    local list, last = {}, -9
    for t = from, to, 0.04 do
        if M.value(c, key, t + 0.04) - M.value(c, key, t - 0.06) > 0.12 and t - last > 0.18 then
            list[#list + 1], last = t, t
        end
    end
    return list
end
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c, again = level(mode), level(mode)
    assert(#c.plan.events == #again.plan.events)
    for i, q in ipairs(c.plan.events) do
        assert(q.time == again.plan.events[i].time and q.thin == again.plan.events[i].thin)
    end
    local on, waves, chance, moments, played = 0, 0, 0, 0, 0
    for _, scene in ipairs(c.plan.scenes) do
        local last
        for _, q in ipairs(scene.shapes) do
            -- The distance between two waves is a promise, whatever the rhythm.
            local at = M.value(c, "flowClock", q.time)
            if last and scene.lead then
                assert(at - last >= 0.85 * balance.show[mode].rows * q.gap / q.speed - 0.13)
            end
            last = at
        end
        if scene.lead and not scene.special then
            played = played + 1
            local notes = starts(c, Groove.curve(c, scene.lead), scene.time, scene.stop)
            local function near(t)
                for _, n in ipairs(notes) do
                    if math.abs(n - t) <= 0.08 then
                        return 1
                    end
                end
                return 0
            end
            for _, q in ipairs(scene.shapes) do
                on, waves = on + near(q.time), waves + 1
            end
            for t = scene.time, scene.stop, 0.05 do
                chance, moments = chance + near(t), moments + 1
            end
        end
    end
    -- On Hell more waves fly than the instrument has notes. Beats fill the space between.
    assert(
        played >= 5 and on / waves > (mode == "hell" and 0.45 or 0.5) and on / waves > 1.4 * chance / moments,
        mode .. " " .. on / waves .. " " .. chance / moments
    )
end

-- A map with an empty layer still makes a level. Nobody plays what is not there.
do
    local c = level("normal", function(c)
        for i in ipairs(c.features.bass) do
            c.features.bass[i] = 0
        end
    end)
    for _, scene in ipairs(c.plan.scenes) do
        -- Where the melody has the line, the big waves leave it more room.
        assert(scene.special or #scene.shapes > (scene.sung and 2 or 3))
        assert(scene.lead ~= "bass")
    end
end

-- Between the gates of the drop there is always something in the air, and every
-- column keeps away from the gates.
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c, found = level(mode), false
    for _, scene in ipairs(c.plan.scenes) do
        if scene.special == "rush" then
            found = true
            local gates, columns = {}, {}
            for _, q in ipairs(c.plan.events) do
                if q.scene == scene then
                    local list = q.shot == "stream" and columns or gates
                    list[#list + 1] = q
                end
            end
            assert(#gates >= 2 and #columns >= 2)
            for _, q in ipairs(columns) do
                assert(q.gap >= 1.15 * balance.show[mode].gap)
                for _, gate in ipairs(gates) do
                    local apart = M.value(c, "flowClock", q.arrive) - M.value(c, "flowClock", gate.arrive)
                    assert(math.abs(apart) > Show.clear)
                end
            end
        end
    end
    assert(found)
end
print("PASS: every instrument plays its notes and the drop is filled")
