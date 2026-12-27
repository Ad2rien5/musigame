-- A machine plays the song with bullets. Every instrument keeps its own shots,
-- choruses are fuller than verses and ways exist without being cut open.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
-- The earlier machines stay tested although the game now plays steps.
local function classic(c)
    c.classic = true
    return c
end
local O = require("music_run.orchestra")
local Machines = require("music_run.machines")
local Groove = require("music_run.groove")
local Attacks = require("music_run.attacks")
local Voices = require("music_run.voices")
local Fair = require("music_run.fair")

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
local function level(star, mode, cast)
    local c = M.compile(classic(J.decode(raw)))
    c.plan.profile.difficulty, c.mode = star, mode
    if cast then
        local real = Machines.cast
        Machines.cast = function()
            return { cast, cast, cast }
        end
        c.plan.events = O.compose(c, c.plan, M.value)
        Machines.cast = real
    else
        c.plan.events = O.compose(c, c.plan, M.value)
    end
    return c
end
local function shots(c)
    local sum, bars, bySource = {}, {}, {}
    local a = M.new(c, c.plan.start, c.duration)
    for _, q in ipairs(c.plan.events) do
        if q.scene.style and not q.support then
            for _, e in ipairs(Attacks.make(a, q, M.value)) do
                local name = q.scene.style.name
                sum[name] = (sum[name] or 0) + #(e.shots or {})
                for _, b in ipairs(e.shots or {}) do
                    assert(b.speed <= 250.001, (q.voice or "sign") .. b.speed)
                end
                if e.kind == "voice" then
                    assert(e.core == Voices.core[q.voice] and e.stop <= q.scene.leave + 0.05)
                    bySource[q.voice] = true
                end
            end
        end
    end
    local total = 0
    for _, s in ipairs(c.plan.scenes) do
        if s.style then
            bars[s.style.name] = (bars[s.style.name] or 0) + #s.bars
        end
    end
    for name, n in pairs(sum) do
        total, sum[name] = total + n, n / bars[name]
    end
    return sum, total, bySource
end
for _, name in ipairs({ "turntable", "drumkit", "equalizer", "strings", "lasers" }) do
    -- All five machines can play every star, and nobody is ever locked in.
    for star = 1, 5, 2 do
        local c = level(star, "normal", name)
        local sum, _, heard = shots(c)
        assert(heard.kick and heard.lead and heard.fan and heard.siege, name .. star)
        assert(sum.chorus >= 2.5 * sum.verse, name .. " chorus " .. sum.chorus .. " verse " .. sum.verse)
        local worst, lost = Fair.measure(M.new(c, c.plan.start, c.duration), M, Attacks.make)
        assert(#lost == 0, name .. " leaves no way")
        for _, room in pairs(worst) do
            assert(room >= Fair.room, name .. " leaves " .. room)
        end
    end
end
-- Modes change how much flies, never when it flies.
local easy, normal, hell = level(4, "easy"), level(4, "normal"), level(4, "hell")
assert(#easy.plan.events == #hell.plan.events)
for i, q in ipairs(easy.plan.events) do
    assert(q.time == hell.plan.events[i].time and q.voice == hell.plan.events[i].voice)
end
local _, a = shots(easy)
local _, b = shots(normal)
local _, d = shots(hell)
assert(a < b and b < d)
-- Before a chorus the world holds its breath and starts again without a jump.
do
    local c = normal
    assert(#c.plan.hangs > 0)
    for _, h in ipairs(c.plan.hangs) do
        local function clock(t)
            return M.value(c, "flowClock", t)
        end
        assert(clock(h.to - 0.05) - clock(h.from + 0.05) < 1e-6 and clock(h.to + 0.4) > clock(h.to) + 0.1)
        assert(M.value(c, "hush", (h.from + h.to) / 2) > 0.5)
        assert((clock(h.to + 0.12) - clock(h.to)) / 0.12 < 2.5)
    end
end
-- No shot appears on top of the player.
do
    local c = normal
    local g = M.new(c, c.plan.start, c.duration)
    local e = { shots = { { x = 640, y = 360 }, { x = 900, y = 360 }, { px = 660, py = 360, x = 0, y = 0, from = 2 } } }
    Voices.guard(g, e, 1)
    assert(e.shots[1].gone and not e.shots[2].gone and not e.shots[3].gone)
    Voices.guard(g, e, 2)
    assert(e.shots[3].gone)
end
-- A fan keeps the aim of its call. A stream looks again at every birth, once.
do
    local c = normal
    local g = M.new(c, c.plan.start, c.duration)
    local seen = {}
    for _, q in ipairs(c.plan.events) do
        if (q.voice == "fan" or q.voice == "stream") and not seen[q.voice] then
            seen[q.voice] = true
            g.player.x, g.player.y = 300, 500
            local e = Attacks.make(g, q, M.value)[1]
            g.player.x, g.player.y = 1000, 300
            local last = e.shots[#e.shots]
            Voices.guard(g, e, 1e9)
            local x, y = last.px or last.x, last.py or last.y
            local function off(tx, ty)
                return math.abs(last.dx * (ty - y) - last.dy * (tx - x))
            end
            if q.voice == "stream" then
                assert(off(1000, 300) < 1, "a stream follows")
                local dx = last.dx
                g.player.x = 200
                Voices.guard(g, e, 1e9)
                assert(last.dx == dx, "a born shot never turns")
            else
                local middle = e.shots[1 + math.floor(#e.shots / 2)]
                assert(e.target.x == 300 and off(1000, 300) > 60 and middle.speed <= 250)
            end
        end
    end
    assert(seen.fan and seen.stream)
end
-- Every mode keeps the chorus near its own number of shots.
for _, c in ipairs({ easy, normal, hell }) do
    for _, s in ipairs(c.plan.scenes) do
        if s.style and s.style.name == "chorus" then
            assert(s.crowd > 0.7 and s.crowd < 1.35, "crowd " .. s.crowd)
        end
    end
end
print("PASS: groove pattern, instruments, modes and ways through")
