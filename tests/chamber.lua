-- The room follows the song: small in the opening, open in the chorus, round once. Walls
-- never hurt, never push faster than the ship flies and are announced before they move.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Chamber = require("music_run.chamber")
local balance = require("music_run.balance")
local songs = {
    "db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5",
    "0f01d1cb1082ed2013121852fd2f565f3fb2194cff7c741c829226b22d91aae2",
    "2d3b46ec9170df2eed8c5e7b95eba1764492451b3017462e312d131560c74f81",
}
local function chart(id, mode)
    local f = assert(io.open("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
    local c = J.decode(f:read("*a"))
    f:close()
    c.mode = mode or "normal"
    return M.compile(c)
end

-- The ship slides along straight and round walls, and a place it is held at is inside.
for _, room in ipairs({ { 576, 288, 0 }, { 330, 288, 0 }, { 370, 214, 0.35 }, { 420, 288, 1 } }) do
    local w, h, r = room[1], room[2], room[3]
    for i = 0, 71 do
        local x, y = 640 + 900 * math.cos(i * 0.0873), 360 + 700 * math.sin(i * 0.0873)
        local u, v = Chamber.hold(w, h, r, x, y, 8)
        assert(Chamber.inside(w, h, r, u, v, 7.99) and not Chamber.inside(w, h, r, x, y))
        local p, q = Chamber.hold(w, h, r, u, v, 8)
        assert(math.abs(p - u) + math.abs(q - v) < 1e-6, "the wall pushes a ship that is inside")
    end
end

local kinds = {}
for _, id in ipairs(songs) do
    local c = chart(id)
    local plan, again = c.plan, chart(id).plan
    assert(#plan.chamber == #again.chamber, "a song gets another room every time")
    local rounds = 0
    for i, k in ipairs(plan.chamber) do
        kinds[k.to[1] .. "/" .. k.to[2] .. "/" .. k.to[3]] = true
        assert(k.to[1] >= 300 and k.to[2] >= 186, "no room to move both ways")
        assert(again.chamber[i].time == k.time and k.stop < plan.finish + 1)
        rounds = rounds + (k.to[3] == 1 and 1 or 0)
        -- A new shape only comes with a scene. Before a chorus the same one gets closer.
        local border = i == 1 or k.small
        for _, s in ipairs(plan.scenes) do
            border = border or k.time >= s.time - 0.03 and k.time < s.time + 1 or s == plan.last
        end
        assert(border, "the room changes inside a scene")
    end
    assert(rounds >= 1 or plan.finish - plan.start < 90, "the round room is missing")
    for i, s in ipairs(plan.scenes) do
        local w, h, r = Chamber.at(plan, s.stop - 0.2)
        if s.special or s.style.name == "chorus" and plan.scenes[i - 1] and not s.special and w == 576 then
            assert(w == 576 and h == 288 and r == 0, "gates need the whole width")
        end
    end
    local w = Chamber.at(plan, plan.start + 1)
    assert(w < 400, "the song opens in a small room")
    -- Walls come closer slowly enough, whatever the player does.
    local lastW, lastH = Chamber.at(plan, plan.start)
    for t = plan.start + 0.02, plan.finish, 0.02 do
        local a, b, r = Chamber.at(plan, t)
        assert(lastW - a < 0.02 * 330 and lastH - b < 0.02 * 330, "a wall is faster than the ship")
        assert(a <= 576 and b <= 288 and r >= 0 and r <= 1)
        lastW, lastH = a, b
    end
    -- Every large change is announced at least a beat ahead.
    for i = 2, #plan.chamber do
        local k = plan.chamber[i]
        if not k.small and k.time - plan.chamber[i - 1].time > 1 then
            assert(Chamber.coming(plan, k.time - 0.5), "the walls move without a warning")
        end
    end
    -- The run holds the ship inside at every moment, and walls cost no life.
    local a = M.new(c, plan.start, c.duration)
    a.memory.events, a.index = {}, 1
    while a.time < plan.finish - 0.1 do
        M.update(a, a.time + 0.05, math.cos(a.time), math.sin(1.3 * a.time))
        local x, y, r = Chamber.at(plan, a.time)
        assert(Chamber.inside(x, y, r, a.player.x, a.player.y, 7.9), "the ship left the room")
    end
    assert(a.hp == balance.lives)
end
local n = 0
for _ in pairs(kinds) do
    n = n + 1
end
assert(n >= 7, "the rooms of different songs look alike")

-- Relaxed keeps more space.
local easy, normal = chart(songs[1], "easy").plan, chart(songs[1]).plan
assert(Chamber.at(easy, easy.start + 1) > Chamber.at(normal, normal.start + 1))

-- The notes of the melody instruments decide where their attack plays.
do
    local f = {
        energy = {},
        other = {},
        drums = {},
        bass = {},
        vocals = {},
        kick = {},
        snare = {},
        onset = {},
        hat = {},
    }
    for i = 1, 501 do
        for _, list in pairs(f) do
            list[i] = 0
        end
        -- A chord that never fades: its loudness shows no attack at all.
        f.energy[i], f.other[i] = 0.5, 0.8
    end
    local c = M.prepare({ fps = 25, features = f, notes = { times = { 2, 4, 6.5 }, sure = { 1, 0.8, 0.6 } } })
    local Groove, Steps = require("music_run.groove"), require("music_run.steps")
    assert(Groove.curve(c, "other") == "played" and Groove.curve(c, "bass") == "bass")
    assert(Steps.heard(c, 4, M.value) and not Steps.heard(c, 5.2, M.value))
    c.features.played = nil
    assert(Groove.curve(c, "other") == "other" and not Steps.heard(c, 4, M.value))
end
print("PASS: rooms follow the song, walls are slow, announced and harmless, notes are heard")
