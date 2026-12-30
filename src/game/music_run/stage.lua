local g = love.graphics
local S = {}
local sim = require("music_run.runtime")
local Palette = require("music_run.palette")
local Themes = require("music_run.themes")
local balance = require("music_run.balance")
local mint = { 0.29, 1, 0.86 }
local function line(x, y, r, angle)
    g.line(x, y, x + r * math.cos(angle), y + r * math.sin(angle))
end

--- Four skylines, one for each instrument that can lead a song.
local skyline = {}
function skyline.city(k, bass)
    for i = 0, 79 do
        local h = (14 + ((i * 37) % 57)) * (0.5 + bass * 0.5)
        g.setColor(0.06, 0.046, 0.16)
        g.rectangle("fill", i * 16, 432 - h, 15, h)
        g.setColor(k.line[1], k.line[2], k.line[3], 0.25)
        g.rectangle("fill", i * 16, 432 - h, 15, 2)
    end
end
function skyline.peaks(k, bass)
    for row = 0, 1 do
        local px, py
        for i = 0, 16 do
            local x = i * 80 + 30 * row
            local y = 432
                - (i % 2 == 0 and 14 or 50 + (i * 53) % 70) * (1 - 0.35 * row) * (0.75 + 0.35 * bass)
            if px then
                g.setColor(0.04 + 0.02 * row, 0.035, 0.12 + 0.05 * row)
                g.polygon("fill", px, 432, px, py, x, y, x, 432)
                g.setColor(k.line[1], k.line[2], k.line[3], 0.35)
                g.line(px, py, x, y)
            end
            px, py = x, y
        end
    end
end
function skyline.aurora(k, bass, motion)
    for row = 0, 2 do
        for i = 0, 63 do
            local x = i * 20
            local y = 150
                + 44 * row
                + 34 * math.sin(0.21 * i + 0.5 * motion + 1.7 * row)
                + 16 * math.sin(0.47 * i - 0.3 * motion)
            local c = row == 1 and k.sun or k.line
            g.setColor(c[1], c[2], c[3], 0.05 + 0.05 * bass)
            g.rectangle("fill", x, y, 18, 150)
            g.setColor(c[1], c[2], c[3], 0.22)
            g.rectangle("fill", x, y + 146, 18, 3)
        end
    end
end
function skyline.spires(k, bass)
    for i = 0, 25 do
        local x, h = 24 + i * 50, (34 + (i * 61) % 96) * (0.7 + 0.4 * bass)
        g.setColor(0.035, 0.06, 0.12)
        g.polygon("fill", x - 9, 432, x, 432 - h, x + 9, 432)
        g.setColor(k.line[1], k.line[2], k.line[3], 0.34)
        g.line(x - 9, 432, x, 432 - h, x + 9, 432)
        g.line(x, 432 - h, x, 432)
    end
end
local plain = { line = { 0.48, 0.38, 0.98 }, sun = { 0.6, 0.28, 0.8 } }

local function room(a, effects, k)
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
        if k then
            local w = (0.55 + 0.45 * focus) * u * u
            g.setColor(0.021 + k.sky[1] * w, 0.022 + k.sky[2] * w, 0.07 + k.sky[3] * w)
        else
            g.setColor(
                0.025 + 0.15 * hue * u * u,
                0.028 + (0.018 + 0.09 * (1 - hue)) * u,
                0.085 + (0.09 + 0.08 * focus) * u * u
            )
        end
        g.rectangle("fill", 0, (i - 1) * 9, 1280, 9)
    end
    if effects then
        for i = 1, 92 do
            g.setColor(0.48, 0.65, 1, 0.18 + 0.13 * math.cos(i + motion))
            g.circle("fill", (i * 347) % 1280, 78 + (i * i * 31) % 321, i % 3 == 0 and 1.4 or 0.8)
        end
        local beams = k and k.beams or 6
        for i = 0, beams - 1 do
            local x = 66 + i * 1150 / math.max(1, beams - 1)
            local foot = x + 210 * math.sin(i * 1.7 + motion * 0.37)
            local glow = 0.045 + 0.06 * v(c, "vocals", t)
            if k then
                local beam = i % 2 == 0 and k.beam or k.line
                g.setColor(beam[1], beam[2], beam[3], glow)
            else
                g.setColor(i % 2 == 0 and hue or 0.2, 0.28, 1, glow)
            end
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
        if k then
            g.setColor(k.sun[1], k.sun[2], k.sun[3], 0.03)
        else
            g.setColor(hue, 0.22, 0.85, 0.027)
        end
        g.circle("fill", 640, 408, radius + 19 * j)
    end
    for i = 0, 13 do
        local dy = (13 - i) * 7
        local w = math.sqrt(radius * radius - dy * dy)
        if k then
            g.setColor(k.sun[1], k.sun[2], k.sun[3], 0.24 + 0.08 * pulse)
        else
            g.setColor(hue, 0.28, 0.8, 0.21 + 0.06 * pulse)
        end
        g.rectangle("fill", 640 - w, 408 - dy, 2 * w, 6 - i * 0.26)
    end
    skyline[k and k.scenery or "city"](k or plain, bass, motion)
    g.setLineWidth(1)
    local floor = k and k.line or { 0.42, 0.27, 0.87 }
    g.setColor(floor[1], floor[2], floor[3], k and 0.2 or 0.28)
    for i = -16, 16 do
        g.line(640 + i * 40, 432, 640 + i * 152, 720)
    end
    for j = 0, 11 do
        local y = 432 + 288 * ((j + (k and k.back and -1 or 1) * motion * 0.7 % 1) / 12) ^ 2
        g.line(0, y, 1280, y)
    end
    g.setColor(floor[1], floor[2], floor[3], 0.35 + 0.22 * pulse)
    g.line(0, 432, 1280, 432)
    for _, x in ipairs({ 63, 1217 }) do
        for j = 0, 31 do
            local h = 5 + 23 * bass * (0.6 + 0.4 * math.cos(j * 0.8 + motion * 3)) + 10 * pulse
            if k then
                g.setColor(k.line[1], k.line[2], k.line[3], 0.42)
            else
                g.setColor(0.34, 0.59, 1, 0.42)
            end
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

--- A new room spreads from the machine like a wave when the song opens up.
function S.background(a, effects)
    local plan = a.chart.features.heat and a.chart.plan
    if not plan or not plan.scenes then
        return room(a, effects, nil)
    end
    local now
    for _, scene in ipairs(plan.scenes) do
        now = now or a.time < scene.stop and scene or nil
    end
    local k = Palette.room(plan, now)
    local before = now and plan.scenes[now.index - 1]
    local u = now and (a.time - now.time) / 0.7 or 1
    if not effects or not before or u >= 1 or u < 0 or Palette.room(plan, before) == k then
        return room(a, effects, k)
    end
    local x, y = 640, 360
    if now.theme and plan.themes then
        local theme = plan.themes[now.theme == "duet" and "chorus" or now.theme]
        x, y = Themes.at(theme, sim.value(a.chart, "tune", a.time))
    end
    room(a, effects, Palette.room(plan, before))
    local r = 1400 * u * u
    g.stencil(function()
        g.circle("fill", x, y, r)
    end, "replace", 1)
    g.setStencilTest("equal", 1)
    room(a, effects, k)
    g.setStencilTest()
    g.setColor(k.line[1], k.line[2], k.line[3], 1 - u)
    g.setLineWidth(10 * (1 - u) + 2)
    g.circle("line", x, y, math.max(1, r), 64)
end

--- Six lives circle the ship, so nobody looks away to count them. They are
-- quiet until one is lost or few are left.
local function lives(a, hitAt)
    local since = hitAt and a.time - hitAt or 9
    local pulse = sim.value(a.chart, "pulse", a.time)
    local loud = a.hp <= 2 and 1 or math.max(0.38, 1 - math.max(0, since - 1) / 0.8)
    local n = require("music_run.balance").lives
    for i = 1, n do
        local from = -math.pi / 2 + (i - 1) * 2 * math.pi / n + 0.13
        local to = from + 2 * math.pi / n - 0.26
        if i <= a.hp then
            if a.hp == 1 then
                g.setColor(1, 0.19, 0.4, 0.7 + 0.3 * pulse)
            else
                g.setColor(mint[1], mint[2], mint[3], loud)
            end
            g.setLineWidth(a.hp == 1 and 3 + 2 * pulse or 3)
            g.arc("line", "open", 0, 0, 36, from, to, 8)
        elseif i == a.hp + 1 and since < 0.7 then
            -- The lost piece breaks away.
            g.setColor(1, 0.3, 0.45, 1 - since / 0.7)
            g.setLineWidth(5)
            g.arc("line", "open", 0, 0, 36 + 50 * since, from, to, 8)
        end
    end
end

--- The ring a shot has to cross to give power. It is the one gauge: it brightens with
-- every close shot and every step, and beats while it is full or the song is about to
-- open up. A second ring is the shield.
function S.halo(a)
    local p, t, full = a.player, a.time, a.score.flow >= 100
    local r = balance.duel.reach - 6
    local near = a.spark and math.max(0, 1 - (t - a.spark) / 0.25) or 0
    local d = a.dance
    near = math.max(near, d and d.at and 1 - (t - d.at) / 0.25 or 0)
    local soon = full and 0.5 + 0.5 * math.sin(16 * t) or 0
    for _, at in ipairs(a.chart.plan.blasts or {}) do
        if at > t and at - t < 2 then
            soon = 0.5 + 0.5 * math.sin(16 * t)
        end
    end
    if a.score.guard then
        g.setLineWidth(2)
        g.setColor(0.85, 1, 0.97, 0.75)
        for i = 0, 5 do
            local u = i * math.pi / 3 + 0.6 * t
            g.arc("line", "open", p.x, p.y, r + 8, u + 0.1, u + math.pi / 3 - 0.1, 8)
        end
    end
    g.setLineWidth(1.5)
    g.setColor(mint[1], mint[2], mint[3], 0.16 + 0.3 * near)
    g.circle("line", p.x, p.y, r)
    if a.score.flow > 1 then
        g.setLineWidth(2.5 + 2 * near + 2 * soon)
        g.setColor(mint[1], mint[2], mint[3], (full and 0.95 or 0.6) + 0.35 * math.max(near, soon))
        g.arc("line", "open", p.x, p.y, r, -math.pi / 2, -math.pi / 2 + 2 * math.pi * a.score.flow / 100, 40)
    end
end

function S.ship(a, effects, hitAt)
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
    if a.chart.plan and a.chart.plan.scenes then
        S.halo(a)
    end
    g.push()
    g.translate(p.x, p.y)
    -- In levels made of strikes the ship is exactly what can be hit. Nothing
    -- circles it, and it turns to glass while it cannot be hurt.
    local small = a.chart.plan and a.chart.plan.scenes
    local safe = a.time < a.immune
    -- Flow fills a ring around the ship, so the eyes never leave the shots.
    local flow = not small and a.chart.plan and a.score.flow / 100 or 0
    if flow > 0.02 then
        g.setColor(mint[1], mint[2], mint[3], flow >= 1 and 1 or 0.75)
        g.setLineWidth(3)
        g.arc("line", "open", 0, 0, 26, -math.pi / 2, -math.pi / 2 + 2 * math.pi * flow, 40)
    end
    if a.chart.plan and a.chart.plan.scenes and (not small or hitAt and a.time - hitAt < 1.2) then
        lives(a, hitAt)
    end
    -- The hull eases into turns and stretches with speed. Control stays instant.
    local want = math.atan2(p.fy, p.fx)
    local blend = 1 - math.exp(-18 * math.min(0.1, math.max(0, a.time - (a.shipAt or a.time))))
    a.shipAngle = (a.shipAngle or want)
        + ((want - (a.shipAngle or want) + math.pi) % (2 * math.pi) - math.pi) * blend
    a.shipAt = a.time
    local bank = (want - a.shipAngle + math.pi) % (2 * math.pi) - math.pi
    g.rotate(a.shipAngle)
    if small then
        g.scale(0.78)
        g.translate(-1, 0)
        if safe then
            -- A clear blink: this ship cannot be hurt right now.
            local on = math.floor(a.time * 12) % 2 == 0
            g.setColor(1, 1, 1, on and 0.75 or 0.2)
            g.setLineWidth(2)
            g.polygon("line", 16, 0, -12, -11, -7, 0, -12, 11)
            g.pop()
            return
        end
    else
        g.setColor(0.19, 1, 0.89, 0.16)
        g.circle("fill", 0, 0, 18)
    end
    g.scale(1 + 0.12 * math.abs(bank), 1 - 0.3 * math.min(1, math.abs(bank)))
    g.setColor(0.4, 0.55, 1)
    g.polygon("fill", -5, -4, -19, -0, -5, 4)
    g.setColor(0.02, 0.17, 0.24)
    g.polygon("fill", 16, 0, -12, -11, -7, 0, -12, 11)
    g.setColor(mint)
    g.setLineWidth(2)
    g.polygon("line", 16, 0, -12, -11, -7, 0, -12, 11)
    if a.focus then
        -- Only this point can be hit. Holding Shift makes it easy to see.
        g.setColor(0.02, 0.05, 0.1)
        g.circle("fill", 0, 0, 8)
    end
    g.setColor(1, 1, 1)
    g.circle("fill", 0, 0, a.focus and 5.5 or 4)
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
