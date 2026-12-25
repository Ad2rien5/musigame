local cfg = require("config.balance")
local M = {}

--- Sample active play only. Discard history after seeks or silent passages.
function M.sample(d, a)
    local p, t = a.player, a.time
    if a.beat.frozen then
        d.pause = d.pause or t
        return
    elseif d.pause then
        if d.anchor then
            d.anchor.t = d.anchor.t + t - d.pause
        end
        d.history, d.pause = nil, nil
    end
    if not d.anchor or (p.x - d.anchor.x) ^ 2 + (p.y - d.anchor.y) ^ 2 > cfg.campRadius ^ 2 then
        d.anchor = { x = p.x, y = p.y, t = t }
    end
    if d.history and t - d.history[#d.history].t < 0.1 then
        return
    end
    local h = d.history or {}
    d.history = h
    local prev = h[#h] or p
    h[#h + 1] = {
        t = t,
        x = p.x,
        y = p.y,
        dx = p.x - prev.x,
        dy = p.y - prev.y,
        hits = #a.hits,
        dash = a.dashes,
        graze = a.grazes,
        success = a.perfect,
    }
    while h[1].t < t - 15 do
        table.remove(h, 1)
    end
    local distance, edge, turns, center = 0, 0, 0, 0
    d.heat = {}
    for i, v in ipairs(h) do
        distance = distance + math.sqrt(v.dx ^ 2 + v.dy ^ 2)
        if math.min(v.x, 1600 - v.x, v.y, 900 - v.y) < 125 then
            edge = edge + 1
        end
        if math.abs(v.x - 800) < 250 and math.abs(v.y - 450) < 175 then
            center = center + 1
        end
        local cell = 1 + math.floor(v.x / 200) + 8 * math.floor(v.y / 180)
        d.heat[cell] = (d.heat[cell] or 0) + 1
        if i > 1 and v.dx * h[i - 1].dx + v.dy * h[i - 1].dy < 0 then
            turns = turns + 1
        end
    end
    local first = h[1]
    local recent = h[math.max(1, #h - 3)]
    local dt = math.max(0.1, t - recent.t)
    d.vx, d.vy = (p.x - recent.x) / dt, (p.y - recent.y) / dt
    d.speed, d.edge, d.center = distance / math.max(0.1, t - first.t), edge / #h, center / #h
    d.turns, d.dashes, d.success = turns, a.dashes - first.dash, a.perfect - first.success
    d.recovery = #a.hits - first.hits >= 2
    local loop = distance > 1200 and (p.x - first.x) ^ 2 + (p.y - first.y) ^ 2 < (distance * 0.4) ^ 2
    d.style = t - d.anchor.t >= cfg.campTime and "camper"
        or d.recovery and "recovery"
        or d.edge > 0.55 and "edge"
        or d.speed < 140 and "passive"
        or (a.grazes - first.graze >= 4 or d.success >= 3) and "aggressive"
        or loop and "circle"
        or "runner"
end
return M
