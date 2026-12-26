local Machines = require("music_run.machines")
local balance = require("music_run.balance")
-- Small enemies. They share the stage with a machine and fire on its free beats.
local N = {}
local atan = math.atan2 or math.atan

--- Position follows song time alone, so every frame rate sees the same enemy.
function N.position(scene, i, t)
    local side = (i + scene.index) % 2 == 0 and 1 or -1
    local settle = math.max(0, 1 - (t - scene.time) / 0.9) ^ 2 + math.max(0, 1 - (scene.clear - t) / 0.4) ^ 2
    return 640 + side * (536 + 130 * settle), 176 + 62 * math.sin(0.9 * t + 2 * i)
end

--- A resident answers from its post. A visitor drops in on a parked player.
function N.fire(a, q, v)
    local p, e = a.player, Machines.event(q, "aimed")
    local x, y
    if q.minion then
        x, y = N.position(q.scene, q.minion, q.time)
    else
        -- It takes the wall next to the player, far enough to leave time to react.
        x = p.x < 640 and 104 or 1176
        y = p.y < 360 and math.min(610, p.y + 400) or math.max(110, p.y - 400)
        e.visitor = true
    end
    e.shots, e.support, e.emitter = {}, true, { x = x, y = y }
    e.target = { x = p.x, y = p.y }
    local aim = atan(p.y - y, p.x - x)
    for row = 0, q.star > 3 and 1 or 0 do
        for i = -1, 1 do
            local u = aim + 0.17 * i
            Machines.shoot(p, e, x - 34 * row * math.cos(u), y - 34 * row * math.sin(u), u, balance.speed)
        end
    end
    for _, b in ipairs(e.shots) do
        b.kind = "needle"
    end
    return #e.shots > 0 and Machines.finish(a.chart, e, v) or nil
end
return N
