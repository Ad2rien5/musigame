-- Dancing: flying the way the melody pushes, beat after beat, clears the shots nearby.
-- Standing still or flying against it does not.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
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
    local a, waves = M.new(c, c.plan.start, c.duration), 0
    while a.time < a.finish - 0.1 do
        a.immune = 1e9
        local scene, p = Orchestra.scene(c.plan, a.time), a.player
        local dx, dy, force = Dance.current(c, scene, p.x, p.y, M.value(c, "turn", a.time))
        assert(force >= 0 and force <= 1.001 and dx * dx + dy * dy < 1.001)
        assert(force == 0 or not scene.special, "a rest has a current")
        local k = force > 0.5 and 0.6 * side or 0
        M.update(a, a.time + 0.04, k * dx, k * dy)
        local wave = a.dance and a.dance.wave
        if wave and wave.time == a.time then
            waves = waves + 1
            -- Nothing is left close to the player.
            for _, e in ipairs(a.active) do
                local h = e.shots and a.time >= e.time and M.shape(c, e, a.time, true)
                for _, b in ipairs(h and h.shots or {}) do
                    if require("music_run.shots").live(h, b) then
                        local x, y = b.x + b.dx * h.distance - p.x, b.y + b.dy * h.distance - p.y
                        assert(x * x + y * y >= (balance.dance.reach - 8) ^ 2, "a shot survived the wave")
                    end
                end
            end
        end
    end
    return Dance.share(a), a.dance.waves, waves
end

for _, known in ipairs({ true, false }) do
    -- Once with the known machines and once with the attacks of the song.
    local own = nil
    if known then
        own = false
    end
    local with, waves = play(1, own)
    local still, none = play(0, own)
    local against, never = play(-1, own)
    assert(with > 0.4 and waves >= 2, "nobody can dance: " .. with .. " " .. waves)
    assert(still == 0 and none == 0 and against < 0.1 and never == 0, "dancing for nothing")
end
print("PASS dance: with the song, not against it")
