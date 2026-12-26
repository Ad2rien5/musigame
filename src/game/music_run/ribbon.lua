-- The singing voice, or the lead when nobody sings, is a light that wanders the
-- arena. Its height follows the melody. Staying near it pays, but it does not
-- know where the attacks are, so it is never a sign for the safe way.
local R = { near = 95 }
local sin, cos = math.sin, math.cos

local function scene(plan, t)
    for _, s in ipairs(plan.scenes or {}) do
        if t < s.stop then
            return s
        end
    end
end

--- Where the voice is and how loud, from 0 to 1.
function R.at(c, t, v)
    local s = scene(c.plan, t)
    if not s or s.index == 1 or s.guest == "swarm" or s.machine == "spot" or t < s.time then
        return 0, 0, 0
    end
    local alpha = v(c, "voice", t) * math.max(0, math.min(1, (t - s.time) / 0.6, (s.clear - t) / 0.4))
    local pitch = math.max(0, math.min(1, (590 - v(c, "route", t)) / 420))
    local u = 0.55 * (t - s.time) + 2 * s.index
    if s.machine == "turntable" then
        local r = 160 + 85 * pitch
        return 640 + 1.5 * r * cos(u), 360 + 0.84 * r * sin(u), alpha
    end
    local top = s.machine == "drumkit" and 300 or 190
    return 640 + 330 * sin(u), 565 - (565 - top) * pitch, alpha
end

function R.update(a, dt, v)
    local x, y, alpha = R.at(a.chart, a.time, v)
    local p, s = a.player, a.score
    if alpha < 0.5 then
        return
    end
    if not a.sung then
        a.sung = true
        a.notice = { time = a.time, text = "RIDE THE VOICE   >   FLOW" }
    end
    if (p.x - x) ^ 2 + (p.y - y) ^ 2 < R.near ^ 2 then
        a.riding, a.rode = a.time, (a.rode or 0) + dt
        s.flow = math.min(100, s.flow + 9 * dt)
        s.points = s.points + 60 * dt * s.mult
    end
end
return R
