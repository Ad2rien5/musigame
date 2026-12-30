-- Dancing: flying the way the melody pushes, beat after beat, fills the gauge and
-- strikes the machine. Standing still or flying against it is worth far less.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Power = require("music_run.power")
local Dance = require("music_run.dance")
local Orchestra = require("music_run.orchestra")
local balance = require("music_run.balance")
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local raw = f:read("*a")
f:close()

local function play(side, themes)
    local c = J.decode(raw)
    c.mode, c.themes = "normal", themes
    c = M.compile(c)
    local a, waves, last, x0, y0 = M.new(c, c.plan.start, c.duration), 0, nil, 0, 0
    while a.time < a.finish - 0.1 do
        a.immune = 1e9
        local scene, p = Orchestra.scene(c.plan, a.time), a.player
        local dx, dy, force = Dance.current(c, scene, p.x, p.y, M.value(c, "turn", a.time))
        assert(force >= 0 and force <= 1.001 and dx * dx + dy * dy < 1.001)
        assert(force == 0 or not scene.special, "a rest has a current")
        local k = force > 0.5 and 0.6 * side or 0
        M.update(a, a.time + 0.04, k * dx, k * dy)
        local blow = a.blow
        if blow and blow ~= last then
            last, waves = blow, waves + 1
            assert(a.score.guard and not blow.scene.special, "a blow without a shield")
            assert(blow.land > blow.time and blow.land - blow.time < 1.5, "a blow has to arrive on a beat")
            for _, at in ipairs(c.plan.blasts) do
                assert(blow.time >= at or blow.time < at - 4.9, "the drop lost its power")
            end
            x0, y0 = blow.x, blow.y
            -- Nothing is left close to the player.
            for _, e in ipairs(a.active) do
                local h = e.shots and a.time >= e.time and M.shape(c, e, a.time, true)
                for _, b in ipairs(h and h.shots or {}) do
                    if require("music_run.shots").live(h, b) then
                        local x, y = b.x + b.dx * h.distance - x0, b.y + b.dy * h.distance - y0
                        assert(x * x + y * y >= (balance.duel.clear - 20) ^ 2, "a shot survived the blow")
                    end
                end
            end
        end
    end
    return Dance.share(a), waves, (Power.cracks(a))
end

for _, known in ipairs({ true, false }) do
    -- Once with the known machines and once with the attacks of the song.
    local own = nil
    if known then
        own = false
    end
    local with, waves, hurt = play(1, own)
    local still, _, idle = play(0, own)
    local against, few = play(-1, own)
    assert(with > 0.4 and waves >= 2, "nobody can dance: " .. with .. " " .. waves)
    assert(still == 0 and against < 0.1 and few < waves and idle < 0.75 * hurt, "dancing for nothing")
end
print("PASS dance: with the song, not against it")
