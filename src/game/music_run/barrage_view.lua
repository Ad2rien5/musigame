local B = require("music_run.barrage")
local sim = require("music_run.runtime")
local g = love.graphics
local V = {}
-- Amber stays reserved for warnings, so no instrument uses it.
V.colors = {
    kick = { 1, 0.22, 0.45 },
    snare = { 0.72, 0.47, 1 },
    hat = { 0.36, 0.78, 1 },
    bass = { 0.62, 1, 0.36 },
    keys = { 1, 0.62, 0.86 },
    vocals = { 0.3, 1, 0.84 },
}
local sprites
local function load()
    sprites = {}
    for name, color in pairs(V.colors) do
        local image = g.newCanvas(96, 96)
        g.push("all")
        g.reset()
        g.setCanvas(image)
        g.translate(48, 48)
        g.scale(3)
        for r = 15, 9, -1 do
            g.setColor(color[1], color[2], color[3], 0.05)
            g.circle("fill", 0, 0, r)
        end
        g.setColor(color)
        if name == "snare" then
            g.polygon("fill", 11, 0, -8, -7, -4, 0, -8, 7)
        elseif name == "hat" then
            g.polygon("fill", 10, 0, 0, -5, -10, 0, 0, 5)
        elseif name == "bass" then
            g.ellipse("fill", 0, 0, 10, 6)
        else
            g.circle("fill", 0, 0, 8)
        end
        g.setColor(1, 0.96, 0.94)
        g.circle("fill", 0, 0, name == "hat" and 2.5 or 3.5)
        g.pop()
        sprites[name] = image
    end
end

--- Shots of one instrument share a texture, which LOVE batches into one draw.
function V.voice(a, e)
    if not sprites then
        load()
    end
    local t = a.time
    local delay = e.time - t
    if delay > 0 then
        local u = 1 - math.min(1, delay / 0.55)
        g.setColor(1, 0.74, 0.26, 0.25 + 0.65 * u)
        g.setLineWidth(1 + 2 * u)
        if e.stem == "hat" then
            for _, b in ipairs(e.shots) do
                g.line(b.x - 9 * u, 76, b.x + 9 * u, 76)
            end
        elseif e.stem ~= "bass" then
            -- Ride along with the moving emitter until it fires.
            local r = 12 + (e.kind == "nova" and 130 or 52) * (1 - u)
            if e.stem == "snare" then
                for side = -1, 1, 2 do
                    local x, y = B.wing(side, t)
                    g.circle("line", x, y, r)
                end
            else
                local x, y = B.boss(a.chart, t, sim.value)
                g.circle("line", x, y, r)
            end
        end
        return
    end
    local rays = sim.shape(a.chart, e, e.held or t, true)
    local clock = sim.value(a.chart, "flowClock", e.held or t)
    local beat = sim.value(a.chart, "kick", t)
    local pop = math.max(0, 1 - (t - e.time) / 0.16)
    local scale = (1 + 0.16 * beat + 0.55 * pop) / 3
    g.setColor(1, 1, 1, e.held and 0.35 or 1)
    for _, b in ipairs(rays.shots) do
        if clock < b.out then
            local d = rays.distance
            g.draw(sprites[e.stem], b.x + b.dx * d, b.y + b.dy * d, b.angle, scale, scale, 48, 48)
        end
    end
end
local pi = math.pi
local function crown(x, y, t, level, pulse, scale)
    g.push("all")
    g.translate(x, y)
    g.scale(scale, scale)
    g.setColor(0.42, 0.12, 1, 0.16)
    g.circle("fill", 0, 0, 38 + 12 * pulse)
    for side = -1, 1, 2 do
        g.push()
        g.scale(side, 1)
        for j = 1, 2 + math.floor(level / 2) do
            local w = 24 + 10 * j
            local lift = -5 - 6 * j + 6 * math.sin(3 * t + j * 0.55) - pulse * 7
            g.setColor(0.18, 0.09, 0.38)
            g.polygon("fill", 14, 3, w, lift, w - 7, lift + 16, 20, 16)
            g.setColor(0.51 + 0.09 * j, 0.38, 0.99)
            g.line(15, 3, w, lift, w - 7, lift + 16, 20, 16)
        end
        g.pop()
    end
    g.setColor(0.09, 0.04, 0.22)
    g.polygon("fill", 0, 29, -26, -4, -16, -23, 16, -23, 26, -4)
    g.setColor(0.82, 0.61, 1)
    g.setLineWidth(2)
    g.polygon("line", 0, 29, -26, -4, -16, -23, 16, -23, 26, -4)
    g.rotate(t * 0.8)
    for j = 0, 3 do
        g.arc("line", "open", 0, 0, 15 + 4 * pulse, j * pi / 2, j * pi / 2 + 1.12)
    end
    g.setColor(1, 0.32, 0.61)
    g.circle("fill", 0, 0, 7 + 5 * pulse)
    g.setColor(1, 0.94, 1)
    g.circle("fill", 0, 0, 4)
    g.pop()
end
function V.boss(a)
    local t = a.time
    local pulse = sim.value(a.chart, "pulse", t)
    local x, y = B.boss(a.chart, t, sim.value)
    local part = a.memory.parts[a.memory.index]
    if not a.chart.plan or part then
        local size = (not part or part.boss) and 1 or 0.72
        local profile = a.chart.plan and a.chart.plan.profile.boss
        g.push("all")
        g.translate(x, y)
        g.setColor(0.64, 0.45, 1, 0.65)
        g.setLineWidth(2)
        if profile == "Architect" then
            g.rotate(t * 0.32)
            g.rectangle("line", -33, -33, 66, 66, 6)
        elseif profile == "Storm" then
            g.rotate(t * 1.6)
            for _ = 1, 10 do
                g.rotate(math.pi / 5)
                g.line(0, 32, 8, 42 + 11 * pulse)
            end
        elseif profile == "Hunter" then
            g.line(-22, 25, 0, 38 + 6 * pulse, 22, 25)
        elseif profile == "Phantom" then
            g.ellipse("line", 0, 0, 44 + 10 * pulse, 29)
        elseif profile == "Conductor" then
            for i = -4, 4 do
                g.line(i * 9, 28, i * 9, 32 + 10 * math.abs(math.sin(i + t * 3)))
            end
        end
        g.pop()
        crown(x, y, t, a.level, pulse, size)
    end
    for _, e in ipairs(a.active) do
        local dt = t - e.time
        if dt >= 0 and dt < 0.19 and not e.held and e.barrage then
            local u = dt / 0.19
            g.setColor(1, 0.67, 0.95, 1 - u)
            g.setLineWidth(2)
            for i = 1, e.kind == "side" and 2 or 1 do
                local b = e.shots[i]
                if b and e.kind ~= "crystal" then
                    g.circle("line", b.x, b.y, 6 + u * 30)
                end
            end
        end
    end
    local wing = 0
    for _, e in ipairs(a.active) do
        if e.kind == "side" and t <= e.time + 0.7 then
            wing = math.max(wing, math.min(1, (t - e.time + 0.96) * 3, (e.time + 0.7 - t) * 3))
        end
    end
    if wing > 0 then
        for side = -1, 1, 2 do
            local u, w = B.wing(side, t)
            crown(u, w, t, 1, pulse, 0.58 * wing)
        end
    end
end
function V.draw(a, e, h, pre, color)
    local k = e.kind
    local delay = e.time - a.time
    if e.impactTime and not e.held then
        local dt = e.impactTime - a.time
        if e.target and dt > 0 then
            g.setColor(1, 0.76, 0.25, 0.9)
            g.circle("line", e.target.x, e.target.y, 7 + dt * 23)
        end
        if dt <= 0 and dt > -0.14 then
            g.setColor(1, 0.65, 0.85, 1 + dt / 0.14)
            g.circle("line", h.shots[1].x, h.shots[1].y, 8 - 105 * dt)
        end
    end
    if pre then
        g.setColor(1, 0.72, 0.24, 0.38)
        g.setLineWidth(1)
        for i, b in ipairs(e.shots) do
            local length = k == "needle" and 1300 or k == "crystal" and 85 or 40
            if k == "needle" or k == "crystal" or i % 3 == 1 then
                g.line(b.x, b.y, b.x + b.dx * length, b.y + b.dy * length)
            end
            if i == 1 or (k == "side" and i == 2) then
                g.circle("line", b.x, b.y, 10 + delay * 26)
            end
        end
        return
    end
    if h.waiting then
        local b = h.shots[1]
        local r = 12 + 26 * (e.impactTime - a.time)
        g.setColor(1, 0.74, 0.28, 0.9)
        g.circle("line", b.x, b.y, r)
        for i = 1, #h.shots, 3 do
            local ray = h.shots[i]
            local x, y = b.x + ray.dx * r, b.y + ray.dy * r
            g.polygon("fill", x - 3, y, x, y - 5, x + 3, y, x, y + 5)
        end
        return
    end
    -- Echo the sampled path instead of drawing a straight tail on curling shots.
    local trail
    if not e.held and (k == "helix" or k == "spiral" or k == "butterfly") then
        trail = sim.shape(a.chart, e, math.max(e.time, a.time - 0.105)).shots
    end
    for i, b in ipairs(h.shots) do
        if
            b.x > 42
            and b.x < 1238
            and b.y > 50
            and b.y < 670
            and (k ~= "mine" or delay < -0.75 or i == 1)
        then
            if trail then
                g.setColor(1, 0.24, 0.53, 0.42)
                g.line(trail[i].x, trail[i].y, b.x, b.y)
            end
            g.push()
            g.translate(b.x, b.y)
            g.rotate(math.atan2(b.dy, b.dx))
            g.setColor(color[1], color[2], color[3], 0.19)
            g.circle("fill", 0, 0, 10, 12)
            g.setColor(color[1], color[2], color[3], 0.52)
            if not trail then
                g.line(-4, 0, k == "needle" and -28 or -12, 0)
            end
            g.setColor(color)
            if k == "needle" then
                g.polygon("fill", 11, 0, -8, -6, -5, 0, -8, 6)
            elseif k == "crystal" then
                g.polygon("fill", 10, 0, 0, -6, -10, 0, 0, 6)
            elseif k == "rings" then
                g.circle("line", 0, 0, 6)
            elseif k == "butterfly" then
                g.ellipse("fill", 0, -3, 6, 4)
                g.ellipse("fill", 0, 3, 6, 4)
            elseif k == "nova" or k == "mine" then
                g.rotate(a.time * 3)
                if k == "mine" and delay >= -0.75 then
                    g.circle("line", 0, 0, 8 + 27 * (0.75 + delay))
                end
                for _ = 1, 4 do
                    g.polygon("fill", 0, -4, 9, 0, 0, 4)
                    g.rotate(pi / 2)
                end
            elseif k == "side" then
                g.rectangle("fill", -6, -6, 12, 12, 3)
            elseif k == "helix" then
                g.circle("fill", 0, 0, 7)
                g.circle("fill", -8, 0, 3)
            else
                g.ellipse("fill", 0, 0, 8, 5)
            end
            g.setColor(1, 0.95, 0.88)
            g.circle("fill", 0, 0, 3, 10)
            g.pop()
        end
    end
end
return V
