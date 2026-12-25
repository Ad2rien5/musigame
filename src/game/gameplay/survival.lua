local cfg = require("config.balance")
local tracker = require("ai.behavior_tracker")
local safe = require("ai.path_safety")
local M = {}

--- Lock the warning to the old position, never to the escaping player.
function M.update(a, dt)
    local p, b, t, d = a.player, a.beat, a.time, a.director
    if a.phase then
        local x = a.bossX or 800
        a.bossX = x + math.max(-1, math.min(1, (p.x - x) / 200)) * dt * 110 * a.speed
    end
    if t > (a.lastRisk or 0) + 3 then
        a.combo = math.max(1, a.combo - dt * 0.3)
    end
    if not d or a.custom then
        return
    end
    if a.phase == "defeated" then
        a.zone = nil
        return
    end
    tracker.sample(d, a)
    if b.frozen then
        a.zone = nil
        return
    end
    if a.zone then
        local z = a.zone
        if t >= z.stop then
            a.zone = nil
        elseif t >= z.start and not z.spent then
            z.spent = true
            a.cues.impact = true
            if (p.x - z.x) ^ 2 + (p.y - z.y) ^ 2 < (z.radius + p.hitbox) ^ 2 then
                a:contact(z, -1)
            end
        end
    elseif d.anchor and t - d.anchor.t >= cfg.campTime and t >= (d.nextZone or 0) then
        local fire = t + cfg.warning
        for i = b.index + 1, #a.beats do
            local at = a.beats[i]
            if at >= fire then
                if at - fire < 0.65 then
                    fire = at
                end
                break
            end
        end
        local z = { x = p.x, y = p.y, start = fire, stop = fire + 0.28, radius = cfg.zoneRadius }
        if safe(a, nil, z) then
            a.zone = z
            d.nextZone = fire + 4
            d.reason = "Stationary / area denial"
            a.cues.laser = true
        else
            d.nextZone = t + 0.25
        end
    end
end

function M.dash(a, t)
    local b, p = a.beat, a.player
    local offset = not b.frozen and b:offset(t or a.time)
    local good, perfect = a:windows()
    local risk = a.zone and not a.zone.spent and (p.x - a.zone.x) ^ 2 + (p.y - a.zone.y) ^ 2 < 160 ^ 2
    for _, g in ipairs(a.groups) do
        for _, e in ipairs(g.manager.enemys) do
            if a.time >= g.start + (e.delay or 0) and (p.x - e.x) ^ 2 + (p.y - e.y) ^ 2 < 150 ^ 2 then
                risk = true
            end
        end
    end
    a.blocks = a.blocks + 1
    a.feedback = a.time
    a.verdict = "DASH"
    if offset then
        a.errorSum = a.errorSum + math.abs(offset)
        a.timed = a.timed + 1
        if offset < 0 then
            a.early = a.early + 1
        elseif offset > 0 then
            a.late = a.late + 1
        end
    end
    if not offset or math.abs(offset) > good + 1e-6 then
        a.streak = 0
        return "dash"
    end
    local plus = math.abs(offset) <= perfect + 1e-6
    p.cooldown = plus and 0.6 or 0.8
    a.verdict = plus and "PERFECT" or "GOOD"
    a.perfect = a.perfect + 1
    if plus then
        a.perfectPlus = a.perfectPlus + 1
    end
    if not risk then
        return "perfect"
    end
    a.lastRisk = a.time
    a.streak = a.streak + 1
    a.bestStreak = math.max(a.streak, a.bestStreak)
    a.flashBonus = math.floor((plus and 300 or 120) * a.combo)
    a.score = a.score + a.flashBonus
    if plus then
        a:shockwave(false)
        a.flash = a.time
        if a.phase and a.phase ~= "defeated" and a.shield > 0 then
            a.returns[#a.returns + 1] = { x = p.x, y = p.y, boss = true, damage = 20, life = 2 }
        end
    end
    return "perfect"
end
return M
