-- A pattern repeats its phrase exactly, the loud drums send its waves, and the way
-- through swings out and back once per phrase, at a speed the ship can follow.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Phrase = require("music_run.phrase")
local balance = require("music_run.balance")

-- A kick on one and three, a loud snare on two and four, a voice that is up in the first half.
local plan = { beats = {}, unit = 0.5, beat = 0.5 }
local scene = { bars = {}, shapes = {}, time = 0, stop = 32, style = { name = "verse" } }
for i = 0, 64 do
    plan.beats[i + 1] = i / 2
end
for b = 0, 15 do
    scene.bars[b + 1] = { time = 2 * b, stop = 2 * b + 2, beats = {} }
end
local quiet = {}
local function v(_, key, t)
    local beat = math.floor(2 * t + 0.5)
    local on = t - beat / 2 >= -0.01 and t - beat / 2 < 0.09
    if key == "kick" then
        -- And a soft one on every beat in between.
        return on and not quiet[beat] and (beat % 4 == 0 and 0.9 or beat % 2 == 1 and 0.25) or 0
    elseif key == "snare" then
        return on and beat % 4 == 2 and not quiet[beat] and 0.8 or 0
    elseif key == "tune" then
        return t % 4 < 2 and 0.8 or 0.2
    end
    return key == "energy" and 0.5 or 0
end
local c = { version = "htdemucs-1" }
local x = Phrase.read(c, plan, { scene }, "main", "other", 0.5, v)
assert(x.source == "drums" and x.size == 4 and x.bars == 2 and x.long == 4)
local list = Phrase.write(c, plan, scene, x, 0.5, true, 0, 32, v)
assert(#list == 32, #list)
for i, h in ipairs(list) do
    assert(h.time % 1 == 0 and not h.thin, "a soft beat sends a wave")
    local before = list[i - 4]
    assert(not before or before.step == h.step and before.sway == h.sway and h.time - before.time == 4)
end
-- Hell keeps the soft waves in between, and they are thin.
local dense = Phrase.write(c, plan, scene, x, 0.5, false, 0, 32, v)
assert(#dense == 64, #dense)
assert( dense[2].thin and not dense[1].thin)
-- High while the voice is high, and one way out and back per phrase.
assert(Phrase.sway(x.path, 0.25) > 0.9 and Phrase.sway(x.path, 0.75) < -0.9)
assert(math.abs(Phrase.sway(x.path, 0) - Phrase.sway(x.path, 1)) < 1e-9, "the phrase jumps when it repeats")
-- Silence sends nothing, and the phrase goes on behind it at the right place.
quiet[8], quiet[10] = true, true
local holes = Phrase.write(c, plan, scene, x, 0.5, true, 0, 32, v)
assert(#holes < 32 and holes[#holes].step == list[#list].step)

-- The same on a real song, in every mode.
local pipe =
    assert(io.open("src/game/assets/mr-0f01d1cb1082ed2013121852fd2f565f3fb2194cff7c741c829226b22d91aae2-htdemucs-1.json"))
local raw = pipe:read("*a")
pipe:close()
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    c = J.decode(raw)
    c.mode = mode
    M.compile(c)
    local same, all, known = 0, 0, {}
    for _, s in ipairs(c.plan.scenes) do
        local say, turns = {}, 0
        if s.phrase then
            local key = s.theme or s.machine
            assert(not known[key] or known[key] == s.phrase, "an attack forgot its phrase")
            known[key] = s.phrase
            assert(s.phrase.long >= 3.5 and s.phrase.long < 12)
        end
        for _, q in ipairs(s.special and {} or s.shapes) do
            local id = q.level .. ":" .. q.step
            local old = say[id]
            say[id] = q
            if old then
                all = all + 1
                assert(old.sway == q.sway and old.slide == q.slide and old.door == q.door, "a phrase changed")
                assert(old.gap == q.gap and old.speed == q.speed and old.thin == q.thin)
            end
            -- As fast as the ship can follow with ease.
            local speed = 2 * math.pi * math.abs(q.slide) / q.long
            assert(speed <= 430 * balance.show[mode].steer + 1)
            turns = turns + 1
        end
        same = same + turns
    end
    -- Where a melody has the line, Relaxed sends few big waves.
    assert(all > 0.38 * same, mode .. " hardly repeats a phrase: " .. all / same)
end
-- A song that is fitted to a player keeps its phrases. Only the number of waves and
-- the pace change, and the same factor always writes the same level.
do
    local function fitted(x)
        local d = J.decode(raw)
        d.mode, d.personal = "easy", x
        M.compile(d)
        local speed, n = 0, 0
        for _, q in ipairs(d.plan.events) do
            if q.shot == "shape" then
                speed, n = speed + q.speed, n + 1
            end
        end
        return n, speed / n, d.plan
    end
    local few, slow = fitted(0.8)
    local many, speed, one = fitted(1.2)
    local _, _, two = fitted(1.2)
    assert(many > 1.2 * few and speed > 1.1 * slow, "the fitting is not felt")
    assert(#one.events == #two.events)
    for i, q in ipairs(one.events) do
        assert(q.time == two.events[i].time and q.door == two.events[i].door)
    end
end
print("PASS phrase: the pattern can be heard, learned and followed")
