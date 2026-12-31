local g = love.graphics
local S = {}
local sim = require("music_run.runtime")
local Palette = require("music_run.palette")
local Phrase = require("music_run.phrase")
local Themes = require("music_run.themes")
local balance = require("music_run.balance")
local Power = require("music_run.power")
local Chamber = require("music_run.chamber")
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

-- How present an instrument is around a moment, from 0 to 1, compared with its loud parts.
local function presence(c, layer, t)
    c.stage = c.stage or {}
    local list = c.stage[layer]
    if not list then
        local raw, sorted, now = c.features[layer] or {}, {}, 0
        list = {}
        for i = 1, #raw do
            sorted[i] = raw[i]
        end
        table.sort(sorted)
        local loud = math.max(0.08, sorted[math.max(1, math.floor(0.85 * #sorted))] or 0)
        for i = 1, #raw do
            local want = math.min(1, raw[i] / loud)
            -- Lights come up within a beat and go down slowly.
            now = now + (want - now) * (want > now and 0.16 or 0.035)
            list[i] = now
        end
        c.stage[layer] = list
    end
    local i = 1 + math.floor(t * c.fps)
    return list[math.max(1, math.min(#list, i))] or 0
end

--- Prepare the lights of a song while it loads, so the first picture is not late.
function S.warm(c)
    for _, layer in ipairs({ "drums", "bass", "vocals", "other" }) do
        presence(c, layer, 0)
    end
end

--- The song builds the room. Drums light the floor, the bass lifts the horizon, the voice
-- fills the sky and the melody moves the lamps. Who does not play leaves a dark place.
local function room(a, effects, k)
    local t, c = a.time, a.chart
    local v = sim.value
    local function on(layer)
        return effects and presence(c, layer, t) or 0.4
    end
    local drums, low, voice, tune = on("drums"), on("bass"), on("vocals"), on("other")
    local bass = effects and v(c, "bass", t) or 0
    local pulse = effects and v(c, "pulse", t) * drums or 0
    local kick = effects and v(c, "kick", t) or 0
    local motion = effects and 2.2 * v(c, "flowClock", t) or 0
    g.setColor(0.021, 0.022, 0.074)
    g.rectangle("fill", 0, 0, 1280, 720)
    -- A low contrast horizon, with all decorative light behind the hit layer.
    for i = 1, 48 do
        local u = i / 48
        local w = (0.3 + 0.9 * voice) * u * u
        g.setColor(0.021 + k.sky[1] * w, 0.022 + k.sky[2] * w, 0.07 + k.sky[3] * w)
        g.rectangle("fill", 0, (i - 1) * 9, 1280, 9)
    end
    if effects then
        for i = 1, 92 do
            g.setColor(0.48, 0.65, 1, (0.08 + 0.3 * voice) * (0.75 + 0.25 * math.cos(i + motion)))
            g.circle("fill", (i * 347) % 1280, 78 + (i * i * 31) % 321, i % 3 == 0 and 1.6 or 0.9)
        end
        -- The lamps turn with the melody and shine as long as it plays.
        local swing = 210 * (2 * v(c, "tune", t) - 1)
        for i = 0, k.beams - 1 do
            local x = 66 + i * 1150 / math.max(1, k.beams - 1)
            local foot = x + (i % 2 == 0 and swing or -swing) + 60 * math.sin(i * 1.7 + motion * 0.37)
            local beam = i % 2 == 0 and k.beam or k.line
            g.setColor(beam[1], beam[2], beam[3], 0.015 + 0.13 * tune)
            g.polygon("fill", x - 3, 0, x + 3, 0, foot + 110, 432, foot - 110, 432)
        end
    end
    local radius = 84 + 30 * low + 8 * bass
    for j = 5, 1, -1 do
        g.setColor(k.sun[1], k.sun[2], k.sun[3], 0.015 + 0.035 * low)
        g.circle("fill", 640, 408, radius + 19 * j)
    end
    for i = 0, 13 do
        local dy = (13 - i) * 7
        local w = math.sqrt(math.max(0, radius * radius - dy * dy))
        g.setColor(k.sun[1], k.sun[2], k.sun[3], 0.1 + 0.3 * low + 0.08 * pulse)
        g.rectangle("fill", 640 - w, 408 - dy, 2 * w, 6 - i * 0.26)
    end
    skyline[k.scenery](k, 0.25 * low + 0.75 * low * bass, motion)
    g.setLineWidth(1)
    local floor = k.line
    g.setColor(floor[1], floor[2], floor[3], 0.07 + 0.2 * drums)
    for i = -16, 16 do
        g.line(640 + i * 40, 432, 640 + i * 152, 720)
    end
    for j = 0, 11 do
        local u = ((j + (k.back and -1 or 1) * motion * 0.7 % 1) / 12) ^ 2
        local y = 432 + 288 * u
        g.setColor(floor[1], floor[2], floor[3], 0.07 + 0.2 * drums)
        g.line(0, y, 1280, y)
        if kick > 0.05 then
            -- Every kick lights the floor boards, the near ones most.
            g.setColor(floor[1], floor[2], floor[3], 0.2 * kick * drums * u)
            g.rectangle("fill", 0, y, 1280, 10 + 34 * u)
        end
    end
    g.setColor(floor[1], floor[2], floor[3], 0.2 + 0.3 * drums + 0.2 * pulse)
    g.line(0, 432, 1280, 432)
end

-- Short strokes along a closed line of points.
local function dashes(list, long, gap)
    local left, on = long, true
    for i = 1, #list, 2 do
        local x, y = list[i], list[i + 1]
        local u, v = list[i + 2] or list[1], list[i + 3] or list[2]
        local far = math.sqrt((u - x) ^ 2 + (v - y) ^ 2)
        local at = 0
        while at < far do
            local step = math.min(left, far - at)
            if on then
                local p, q = at / far, (at + step) / far
                g.line(x + (u - x) * p, y + (v - y) * p, x + (u - x) * q, y + (v - y) * q)
            end
            at, left = at + step, left - step
            if left <= 1e-6 then
                on = not on
                left = on and long or gap
            end
        end
    end
end

local walls, soon = {}, {}
--- Where the room ends: a line that glows with the beat. Behind it the stage lies in the
-- dark. One bar before the walls move, strokes show where they will stand: amber when
-- they come closer, white when they open.
function S.edge(a, effects)
    local plan, t = a.chart.plan, a.time
    local pulse = effects and sim.value(a.chart, "pulse", t) or 0
    local w, h, r = Chamber.at(plan, t)
    Chamber.outline(w + 1, h + 1, r, walls)
    if w < 576 or h < 288 or r > 0 then
        g.stencil(function()
            g.polygon("fill", walls)
        end, "replace", 1)
        g.setStencilTest("equal", 0)
        g.setColor(0.008, 0.008, 0.03, 0.74)
        g.rectangle("fill", -1400, -1000, 4080, 2720)
        g.setStencilTest()
    end
    -- Walls that move shine, so the eye sees them come and go.
    local fast = Chamber.moving(plan, t)
    g.setLineWidth(9 + 6 * fast)
    g.setColor(0.5, 0.66, 1, 0.1 + 0.16 * pulse + 0.25 * fast)
    g.polygon("line", walls)
    g.setLineWidth(3)
    g.setColor(0.62 + 0.38 * fast, 0.76 + 0.24 * fast, 1, 0.55 + 0.35 * pulse)
    g.polygon("line", walls)
    if r > 0.9 then
        -- The rim of the round room turns with the beat.
        local turn = 0.35 * sim.value(a.chart, "flowClock", t)
        g.setLineWidth(3)
        g.setColor(0.6, 0.75, 1, 0.3 + 0.5 * pulse)
        for i = 0, 35 do
            local u = turn + i * math.pi / 18
            local far = i % 3 == 0 and 16 or 8
            local cos, sin = math.cos(u), math.sin(u)
            g.line(
                640 + (w + 5) * cos,
                360 + (h + 5) * sin,
                640 + (w + 5 + far) * cos,
                360 + (h + 5 + far) * sin
            )
        end
    end
    local ahead, u = Chamber.coming(plan, t)
    if ahead then
        local open = ahead[1] >= w and ahead[2] >= h
        if open then
            g.setColor(0.85, 0.93, 1, 0.12 + 0.4 * u)
        else
            g.setColor(1, 0.72, 0.25, 0.2 + 0.6 * u)
        end
        g.setLineWidth(2)
        dashes(Chamber.outline(ahead[1] - 1, ahead[2] - 1, ahead[3], soon), 16, 12)
    end
end

--- A new room spreads from the machine like a wave when the song opens up. The room fills
-- the window, whatever its shape is. `x1` to `y2` is what the window shows.
function S.background(a, effects, x1, y1, x2, y2)
    local cover = math.max((x2 - x1) / 1280, (y2 - y1) / 720)
    g.push()
    g.translate(640, 360)
    g.scale(cover)
    g.translate(-640, -360)
    S.rooms(a, effects, cover)
    g.pop()
end

function S.rooms(a, effects, cover)
    local plan = a.chart.plan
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
        x, y = Themes.at(theme, Phrase.tune(a.chart, now, a.time, sim.value))
    end
    x, y = 640 + (x - 640) / cover, 360 + (y - 360) / cover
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
-- quiet until one is lost, comes back or few are left.
local function lives(a, hitAt)
    local since = hitAt and a.time - hitAt or 9
    local pulse = sim.value(a.chart, "pulse", a.time)
    local healed = a.healed and a.time - a.healed or 9
    local loud = a.hp <= 2 and 1 or math.max(0.55, 1 - math.max(0, math.min(since, healed) - 1) / 0.8)
    local r, wide = 24, 3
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
            g.setLineWidth(a.hp == 1 and wide + 2 * pulse or wide)
            local back = i == a.hp and math.max(0, 1 - healed / 0.7) or 0
            g.arc("line", "open", 0, 0, r + 26 * back, from, to, 8)
        elseif i == a.hp + 1 and since < 0.7 then
            -- The lost piece breaks away.
            g.setColor(1, 0.3, 0.45, 1 - since / 0.7)
            g.setLineWidth(5)
            g.arc("line", "open", 0, 0, r + 60 * since, from, to, 8)
        else
            g.setColor(1, 1, 1, 0.12 + (a.hp <= 2 and 0.12 or 0))
            g.setLineWidth(1.5)
            g.arc("line", "open", 0, 0, r, from, to, 8)
        end
    end
end

--- The one gauge. It grows with every beat of the song and brightens with a close
-- shot. Once it is full, an outer ring closes on it with every beat, and
-- both turn white while a strike would be on the beat.
function S.halo(a)
    local p, t, full = a.player, a.time, a.score.flow >= 100
    local r = balance.duel.reach - 6
    local near = a.spark and math.max(0, 1 - (t - a.spark) / 0.25) or 0
    -- Every beat adds a step, and the ring shows it.
    local step = a.filled and math.max(0, 1 - (t - a.filled) / 0.22) or 0
    g.setLineWidth(1.5)
    g.setColor(mint[1], mint[2], mint[3], 0.16 + 0.3 * near)
    g.circle("line", p.x, p.y, r)
    if full then
        local before, after = Power.beats(a.chart.plan, t)
        local long = before and after and after - before or 0.5
        local left = after and after - t or long
        local off = math.min(before and t - before or 9, left)
        local now = off <= Power.window(a)
        local u = 1 - math.min(1, left / long)
        g.setLineWidth(2 + 2 * u)
        g.setColor(mint[1], mint[2], mint[3], 0.15 + 0.75 * u)
        g.circle("line", p.x, p.y, r + 44 * (1 - u))
        if now then
            g.setColor(1, 1, 1, 0.95)
        else
            g.setColor(mint[1], mint[2], mint[3], 0.9)
        end
        g.setLineWidth(now and 6 or 3.5)
        g.circle("line", p.x, p.y, r)
    elseif a.score.flow > 1 then
        local lit = math.max(near, step)
        g.setLineWidth(2.5 + 2.5 * lit)
        g.setColor(
            mint[1] + (1 - mint[1]) * 0.6 * step,
            1,
            mint[3] + (1 - mint[3]) * 0.6 * step,
            0.6 + 0.4 * lit
        )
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
    S.halo(a)
    g.push()
    g.translate(p.x, p.y)
    -- The hull is drawn smaller than its lives and turns to glass while it cannot be hurt.
    local safe = a.time < a.immune
    lives(a, hitAt)
    -- The hull eases into turns and stretches with speed. Control stays instant.
    local want = math.atan2(p.fy, p.fx)
    local blend = 1 - math.exp(-18 * math.min(0.1, math.max(0, a.time - (a.shipAt or a.time))))
    a.shipAngle = (a.shipAngle or want)
        + ((want - (a.shipAngle or want) + math.pi) % (2 * math.pi) - math.pi) * blend
    a.shipAt = a.time
    local bank = (want - a.shipAngle + math.pi) % (2 * math.pi) - math.pi
    g.rotate(a.shipAngle)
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
    g.pop()
end

return S
