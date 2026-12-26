-- A machine plays the drum pattern of the song and always leaves two ways out.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local O = require("music_run.orchestra")
local Route = require("music_run.route")
local Groove = require("music_run.groove")
local Attacks = require("music_run.attacks")
local Score = require("music_run.score")

-- A made-up kit: kicks on one and three, snares on two and four, one odd bar.
local bars = {}
for b = 1, 8 do
    local bar = { time = 2 * b, stop = 2 * b + 2, beats = {} }
    for i = 0, 3 do
        bar.beats[i + 1] = bar.time + i / 2
    end
    bars[b] = bar
end
local function kit(_, key, t)
    local b, u = math.floor(t / 2 + 0.01), t % 2
    if b < 1 or b > 8 then
        return 0
    end
    for i, x in ipairs(b == 8 and { 0.25, 0.625, 1.125, 1.625 } or { 0, 0.5, 1, 1.5 }) do
        if math.abs(u - x) < 0.03 or math.abs(u - 2 - x) < 0.03 then
            return key == (i % 2 == 1 and "kick" or "snare") and 0.9 or 0
        end
    end
    return 0
end
local g = Groove.read({}, bars, kit)
assert(g.source == "drums" and #g.hits == 4 and g.fit > 0.8)
assert(g.fills[8] and not g.fills[1], "only the odd bar is a fill")
local first, later = Groove.pick(g, bars[1], 4, 0.2), Groove.pick(g, bars[5], 4, 0.2)
for i, slot in ipairs({ 1, 5, 9, 13 }) do
    assert(first[i].slot == slot and first[i].voice == (i % 2 == 1 and "kick" or "snare"))
    assert(later[i].slot == slot, "the pattern stays the same")
end
assert(#Groove.pick(g, bars[1], 4, 0.9) == 2 and not Groove.time({}, g, bars[8], first[2], kit))

local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local raw = f:read("*a")
f:close()
for star = 1, 5 do
    local c = M.compile(J.decode(raw))
    c.plan.profile.difficulty, c.plan.cast = star, { "equalizer", "drumkit", "equalizer" }
    c.plan.events = O.compose(c, c.plan, M.value)
    local groove, wide, strikes = 0, 0, 0
    for _, q in ipairs(c.plan.events) do
        if q.groove and not q.big then
            groove = groove + 1
            assert(q.drum == "kick" or q.drum == "snare" or q.drum == "hat")
            local a = M.new(c, c.plan.start, c.duration)
            for _, e in ipairs(Attacks.make(a, q, M.value)) do
                if e.rects or e.lines or e.arcs then
                    strikes = strikes + 1
                    local t = e.time + e.rise
                    local h, free = M.shape(c, e, t), 0
                    for x = 80, 1200, 40 do
                        for y = 88, 632, 32 do
                            free = free + (M.danger(e.kind, h, x, y, 11) and 0 or 1)
                        end
                    end
                    wide = wide + (free / (29 * 18) > 0.4 and 1 or 0)
                    for _, way in ipairs({ c.plan.route, c.plan.second }) do
                        local x, y = Route.at(way, t)
                        assert(not M.danger(e.kind, h, x, y, 11), "both ways stay open")
                    end
                end
            end
        end
    end
    assert(groove > 0 and wide >= 0.9 * strikes, "a small strike leaves the room to the player")
    -- Whoever walks the second way is safe from every groove as well.
    local a, hurt = M.new(c, c.plan.start, c.duration), 0
    a.hp = 1e6
    while a.time < a.finish do
        local t = a.time + 1 / 60
        local scene, before = O.scene(c.plan, t), a.hp
        a.player.x, a.player.y = Route.at(c.plan.second, t)
        a.score.flow = 0
        if not (scene and scene.groove) then
            a.immune = t + 0.05
        end
        M.update(a, t, 0, 0)
        if a.hp < before and (a.source == "equalizer" or a.source == "drumkit") then
            hurt = hurt + 1
        end
    end
    assert(hurt == 0, "the second way is a real way")
end

-- A near strike pays, and pays more with a higher multiplier.
local c = M.compile(J.decode(raw))
local a = M.new(c, c.plan.start, c.duration)
a.score.mult = 1
Score.close(a)
local once = a.score.points
a.score.mult = 3
Score.close(a)
assert(once > 0 and a.score.points == 4 * once and a.score.flow > 0 and a.close.time == a.time)
print("PASS: groove pattern, two open ways and near strikes")
