local g = love.graphics
local S = {}
local sim = require("music_run.runtime")
local mint = { 0.29, 1, 0.86 }
local function line(x, y, r, angle)
    g.line(x, y, x + r * math.cos(angle), y + r * math.sin(angle))
end

function S.background(a, effects)
    local t, c = a.time, a.chart
    local v = sim.value
    local bass = effects and v(c, "bass", t) or 0
    local pulse = effects and v(c, "pulse", t) or 0
    local warmth = effects and v(c, "energy", t) or 0.3
    local motion = effects and (c.features.heat and 2.2 * v(c, "flowClock", t) or v(c, "motion", t)) or 0
    local part = a.memory.parts[a.memory.index]
    local profile = c.plan and c.plan.profile
    local tone = profile
        and ({ Hunter = 0.88, Architect = 0.35, Phantom = 0.54, Storm = 0.75, Conductor = 0.16 })[profile.boss]
    local hue = tone or 0.26 + 0.5 * warmth
    local focus = c.features.heat and v(c, "heat", t) or part and part.norm or 0
    g.setColor(0.021, 0.022, 0.074)
    g.rectangle("fill", 0, 0, 1280, 720)
    -- A low contrast horizon, with all decorative light behind the hit layer.
    for i = 1, 48 do
        local u = i / 48
        g.setColor(
            0.025 + 0.15 * hue * u * u,
            0.028 + (0.018 + 0.09 * (1 - hue)) * u,
            0.085 + (0.09 + 0.08 * focus) * u * u
        )
        g.rectangle("fill", 0, (i - 1) * 9, 1280, 9)
    end
    if effects then
        for i = 1, 92 do
            g.setColor(0.48, 0.65, 1, 0.18 + 0.13 * math.cos(i + motion))
            g.circle("fill", (i * 347) % 1280, 78 + (i * i * 31) % 321, i % 3 == 0 and 1.4 or 0.8)
        end
        for i = 0, 5 do
            local x = 66 + i * 230
            local foot = x + 210 * math.sin(i * 1.7 + motion * 0.37)
            g.setColor(i % 2 == 0 and hue or 0.2, 0.28, 1, 0.045 + 0.06 * v(c, "vocals", t))
            g.polygon("fill", x - 3, 60, x + 3, 60, foot + 125, 432, foot - 125, 432)
        end
    end
    if effects and part and part.stop - t < 0.55 then
        local nextPart = a.memory.parts[a.memory.index + 1]
        if nextPart and nextPart.name == "Drop" then
            g.setColor(0.01, 0.01, 0.04, 0.55 * (1 - (part.stop - t) / 0.55))
            g.rectangle("fill", 64, 72, 1152, 576)
        end
    end
    local radius = 98 + 7 * bass
    for j = 5, 1, -1 do
        g.setColor(hue, 0.22, 0.85, 0.027)
        g.circle("fill", 640, 408, radius + 19 * j)
    end
    for i = 0, 13 do
        local dy = (13 - i) * 7
        local w = math.sqrt(radius * radius - dy * dy)
        g.setColor(hue, 0.28, 0.8, 0.21 + 0.06 * pulse)
        g.rectangle("fill", 640 - w, 408 - dy, 2 * w, 6 - i * 0.26)
    end
    for i = 0, 79 do
        local h = (14 + ((i * 37) % 57)) * (0.5 + bass * 0.5)
        g.setColor(0.06, 0.046, 0.16)
        g.rectangle("fill", i * 16, 432 - h, 15, h)
        g.setColor(0.48, 0.38, 0.98, 0.25)
        g.rectangle("fill", i * 16, 432 - h, 15, 2)
    end
    g.setLineWidth(1)
    g.setColor(0.42, 0.27, 0.87, 0.28)
    for i = -16, 16 do
        g.line(640 + i * 40, 432, 640 + i * 152, 720)
    end
    for j = 0, 11 do
        local y = 432 + 288 * ((j + motion * 0.7 % 1) / 12) ^ 2
        g.line(0, y, 1280, y)
    end
    g.setColor(0.51, 0.32, 0.92, 0.35 + 0.22 * pulse)
    g.line(0, 432, 1280, 432)
    for _, x in ipairs({ 63, 1217 }) do
        for j = 0, 31 do
            local h = 5 + 23 * bass * (0.6 + 0.4 * math.cos(j * 0.8 + motion * 3)) + 10 * pulse
            g.setColor(0.34, 0.59, 1, 0.42)
            g.rectangle("fill", x < 640 and x - h - 7 or x + 7, 80 + 18 * j, h, 3)
        end
    end
    g.setColor(0.38, 0.56, 1, 0.38 + 0.32 * pulse)
    g.rectangle("line", 63, 71, 1154, 578, 7)
    for _, x in ipairs({ 63, 1217 }) do
        for _, y in ipairs({ 71, 649 }) do
            g.setColor(mint)
            g.setLineWidth(2)
            g.line(x + (x < 640 and 23 or -23), y, x, y, x, y + (y < 360 and 23 or -23))
        end
    end
end

function S.ship(a, effects)
    local p = a.player
    if effects then
        -- The flight path is view-only and never feeds the simulation.
        local trail = a.path or {}
        a.path = trail
        local newest = trail[#trail]
        if not newest or a.time < newest.t then
            trail = { { x = p.x, y = p.y, t = a.time } }
            a.path = trail
        elseif a.time - newest.t >= 0.012 then
            trail[#trail + 1] = { x = p.x, y = p.y, t = a.time }
            if #trail > 16 then
                table.remove(trail, 1)
            end
        end
        for i = 2, #trail do
            local k = i / #trail
            g.setColor(0.22, 0.85, 1, 0.5 * k * k)
            g.setLineWidth(1 + 8 * k)
            g.line(trail[i - 1].x, trail[i - 1].y, trail[i].x, trail[i].y)
        end
        if a.spark and a.time - a.spark < 0.32 then
            local u = (a.time - a.spark) / 0.32
            g.setColor(0.2, 1, 0.87, 1 - u)
            for i = 1, 10 do
                local angle = i * math.pi / 5
                line(p.x + 40 * u * math.cos(angle), p.y + 40 * u * math.sin(angle), 5, angle)
            end
        end
    end
    g.push()
    g.translate(p.x, p.y)
    -- Flow fills a ring around the ship, so the eyes never leave the shots.
    local flow = a.chart.plan and a.score.flow / 100 or 0
    if flow > 0.02 then
        g.setColor(mint[1], mint[2], mint[3], flow >= 1 and 1 or 0.75)
        g.setLineWidth(3)
        g.arc("line", "open", 0, 0, 26, -math.pi / 2, -math.pi / 2 + 2 * math.pi * flow, 40)
    end
    -- The hull eases into turns and stretches with speed. Control stays instant.
    local want = math.atan2(p.fy, p.fx)
    local blend = 1 - math.exp(-18 * math.min(0.1, math.max(0, a.time - (a.shipAt or a.time))))
    a.shipAngle = (a.shipAngle or want) + ((want - (a.shipAngle or want) + math.pi) % (2 * math.pi) - math.pi) * blend
    a.shipAt = a.time
    local bank = (want - a.shipAngle + math.pi) % (2 * math.pi) - math.pi
    g.rotate(a.shipAngle)
    g.setColor(0.19, 1, 0.89, 0.16)
    g.circle("fill", 0, 0, 18)
    g.scale(1 + 0.12 * math.abs(bank), 1 - 0.3 * math.min(1, math.abs(bank)))
    g.setColor(0.4, 0.55, 1)
    g.polygon("fill", -5, -4, -19, -0, -5, 4)
    g.setColor(0.02, 0.17, 0.24)
    g.polygon("fill", 16, 0, -12, -11, -7, 0, -12, 11)
    g.setColor(mint)
    g.setLineWidth(2)
    g.polygon("line", 16, 0, -12, -11, -7, 0, -12, 11)
    g.setColor(0.9, 1, 1)
    g.circle("fill", 0, 0, 4)
    if a.time < a.immune then
        g.setColor(0.9, 0.76, 1, 0.65 + 0.3 * math.sin(a.time * 24))
        g.circle("line", 0, 0, 21)
    end
    g.pop()
end

function S.enemy(kind, x, y, dx, dy, color)
    g.push()
    g.translate(x, y)
    g.rotate(math.atan2(dy, dx))
    g.setColor(color)
    g.setLineWidth(2)
    if kind == "orbit" then
        g.circle("line", 0, 0, 12)
        g.line(0, -16, 0, 16)
    elseif kind == "echo" then
        g.polygon("line", 14, 0, 0, -10, -14, 0, 0, 10)
    elseif kind == "intercept" then
        g.line(-8, -13, 10, 0, -8, 13)
        g.line(-14, -10, -2, 0, -14, 10)
    elseif kind == "swarm" then
        g.polygon("line", 9, 0, -7, -8, -7, 8)
    elseif kind == "sentinel" then
        g.rectangle("line", -9, -9, 18, 18)
    else
        g.polygon("line", 14, -12, 6, 0, 14, 12, -12, 6, -12, -6)
    end
    g.pop()
end
return S
