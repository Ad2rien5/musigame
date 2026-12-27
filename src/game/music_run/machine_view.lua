local g = love.graphics
local sim = require("music_run.runtime")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Ribbon = require("music_run.ribbon")
local Power = require("music_run.power")
local label = require("front.menu").label
-- Pink hurts, amber warns, mint is safe. Nothing else may use those colors.
local V = {}
local pi = math.pi
local pink, amber, mint = { 1, 0.24, 0.48 }, { 1, 0.74, 0.26 }, { 0.3, 1, 0.84 }
-- All shades of danger. Drums are pink, the melody magenta and the bass red.
local shades = { big = { 1, 0.2, 0.22 } }
for _, name in ipairs({ "petal", "drop", "bead", "scale", "shard" }) do
    shades[name] = { 0.9, 0.3, 1 }
end
-- Shots meant for the player look hotter and longer than the pattern.
shades.aim = { 1, 0.34, 0.12 }
local sprites
local function tint(c, alpha)
    g.setColor(c[1], c[2], c[3], alpha or 1)
end
-- White core, pink body, dark rim. Shape alone tells what a shot will do.
local outline = {
    orb = function(grow)
        g.circle("fill", 0, 0, 8 + grow)
    end,
    needle = function(grow)
        g.polygon("fill", 19 + 1.6 * grow, 0, 4, -4.4 - grow, -19 - grow, 0, 4, 4.4 + grow)
    end,
    big = function(grow)
        g.circle("fill", 0, 0, 13 + grow)
    end,
    homer = function(grow)
        g.polygon("fill", 13 + 1.3 * grow, 0, 3, -10 - grow, -7 - grow, -8 - grow, -19 - grow, 0, -7 - grow, 8 + grow, 3, 10 + grow)
    end,
    boid = function(grow)
        g.polygon("fill", 13 + 1.5 * grow, 0, -9 - grow, -9 - grow, -5 - grow, 0, -9 - grow, 9 + grow)
    end,
    petal = function(grow)
        g.ellipse("fill", 0, 0, 12 + grow, 7.4 + grow)
    end,
    drop = function(grow)
        g.circle("fill", 3, 0, 7.6 + grow)
        g.polygon("fill", 1, -7.4 - grow, 1, 7.4 + grow, -15 - 1.6 * grow, 0)
    end,
    dot = function(grow)
        g.circle("fill", 0, 0, 5.4 + grow)
    end,
    bead = function(grow)
        g.rectangle("fill", -8 - grow, -8 - grow, 16 + 2 * grow, 16 + 2 * grow, 4)
    end,
    scale = function(grow)
        g.arc("fill", -5 - 0.4 * grow, 0, 13 + grow, -1.25, 1.25)
    end,
    shard = function(grow)
        g.polygon("fill", 13 + 1.5 * grow, 0, 0, -7.6 - grow, -13 - 1.5 * grow, 0, 0, 7.6 + grow)
    end,
    aim = function(grow)
        g.polygon("fill", 17 + 1.5 * grow, 0, 4, -7.4 - grow, -15 - grow, 0, 4, 7.4 + grow)
    end,
    turner = function(grow)
        g.polygon("fill", 11 + 1.4 * grow, 0, -7 - grow, -9 - grow, -3 - grow, 0, -7 - grow, 9 + grow)
    end,
}
local function load()
    sprites = {}
    for name, draw in pairs(outline) do
        local image = g.newCanvas(144, 144)
        g.push("all")
        g.reset()
        g.setCanvas(image)
        g.translate(72, 72)
        g.scale(3)
        g.setColor(0.13, 0, 0.09, 0.85)
        draw(2.4)
        tint(shades[name] or pink)
        draw(0)
        g.setColor(1, 0.97, 0.97)
        if name == "aim" then
            g.polygon("fill", 11, 0, 3, -3, -8, 0, 3, 3)
        elseif name == "needle" then
            g.polygon("fill", 14, 0, 4, -1.8, -10, 0, 4, 1.8)
        elseif name == "homer" then
            g.circle("fill", 3, 0, 5)
        elseif name == "big" then
            g.circle("fill", 0, 0, 6)
        else
            g.circle("fill", 0, 0, name == "dot" and 2.6 or 3.8)
        end
        g.pop()
        sprites[name] = image
    end
end

--- Paint every sprite once. Loading screens call this before the run.
function V.warm()
    if not sprites then
        load()
    end
end

local function shots(a, e, faint)
    local now = faint and e.stop - 0.001 or e.held or a.time
    local rays, clock = sim.shape(a.chart, e, now, true), sim.value(a.chart, "flowClock", now)
    local birth = 1 + 0.5 * math.max(0, 1 - (now - e.time) / 0.16)
    local scale = birth * (1 + 0.14 * sim.value(a.chart, "pulse", a.time)) / 3
    -- One beat before the change, shots tremble and show where they will go.
    local soon = e.turn and now < e.turn and math.max(0, 1 - (e.turn - now) / 0.45) or 0
    if soon > 0 then
        g.setLineWidth(1.5)
        tint(amber, 0.55 * soon)
        local at = e.homing and clock or sim.value(a.chart, "flowClock", e.turn) - 1e-6
        for _, b in ipairs(rays.shots) do
            if b.from and b.from > clock and b.from >= at and b.px then
                local s = b.kind == "homer" and 64 or 34
                s = s / math.max(1, math.sqrt(b.dx * b.dx + b.dy * b.dy))
                g.line(b.px, b.py, b.px + b.dx * s, b.py + b.dy * s)
            end
        end
    end
    -- Hunters drag their past path behind them.
    for _, b in ipairs(e.homing and rays.shots or {}) do
        for k = 1, 7 do
            local at = clock - 0.045 * k
            if at < b.out and at >= (b.from or -1) and rays.distance - 0.045 * k > 0 then
                tint(pink, 0.4 - 0.05 * k)
                local d = rays.distance - 0.045 * k
                g.circle("fill", b.x + b.dx * d, b.y + b.dy * d, 7 - 0.7 * k)
            end
        end
    end
    -- The stage clears by fading. Faded shots are already gone from the collision list.
    if a.frozen then
        -- No music, no motion and no harm.
        g.setColor(0.45, 0.7, 1, 0.7)
    else
        g.setColor(1, 1, 1, faint or e.held and 0.35 or 1)
    end
    for i, b in ipairs(rays.shots) do
        if clock < b.out and clock >= (b.from or 0) then
            local shake = b.kind == "big" and 0.16 * soon * math.sin(now * 70 + i) or 0
            local image = sprites[b.kind or "orb"]
            local x, y = b.x + b.dx * rays.distance, b.y + b.dy * rays.distance
            g.draw(image, x, y, b.angle, scale * (1 + shake), scale * (1 - shake), 72, 72)
        end
    end
end

--- A wave glows at its source just before it leaves. An aimed shot shows its
-- line, so the player knows which place to leave.
local function gather(a, e)
    local w = 1 - (e.time - a.time) / (e.aim and 0.5 or (e.turned or e.voice == "sign") and 0.8 or 0.3)
    if w <= 0 then
        return
    end
    if e.aim then
        local m, dx, dy = e.aim, math.cos(e.aim.angle), math.sin(e.aim.angle)
        tint(amber, 0.25 + 0.55 * w)
        g.setLineWidth(1 + 2 * w)
        for k = 1, 60 do
            g.line(m.x + dx * 26 * k, m.y + dy * 26 * k, m.x + dx * (26 * k + 12), m.y + dy * (26 * k + 12))
        end
        g.circle("line", e.target.x, e.target.y, 26 - 10 * w)
        g.circle("fill", m.x, m.y, 4 + 8 * w)
        return
    end
    tint(amber, 0.7 * w)
    for _, b in ipairs(e.shots) do
        g.circle("fill", b.px or b.x, b.py or b.y, (e.turned and 4 or 2) + (e.turned and 9 or 5) * w)
    end
end

-- Slices of the record and drum sticks. Both fill the room like the columns do.
function V.slab(h, mode, grow)
    grow = grow or 0
    for _, w in ipairs(h.wedges or {}) do
        local half = pi / Machines.slices
        g.arc(mode, 640, 360, w[2] + grow, w[1] - half, w[1] + half, 10)
    end
    if h.band then
        local b = h.band
        local from, to, r1, r2 = b[5] + b[6], b[5] + 2 * pi - b[6], b[3] - grow, b[4] + grow
        if mode == "fill" then
            g.setLineWidth(math.max(1, r2 - r1))
            g.arc("line", "open", b[1], b[2], (r1 + r2) / 2, from, to, 72)
        else
            g.arc("line", "open", b[1], b[2], r1, from, to, 72)
            g.arc("line", "open", b[1], b[2], r2, from, to, 72)
        end
    end
    for _, b in ipairs(h.arcs or {}) do
        local r1, r2 = b[3] - grow, b[4] + grow
        if mode == "fill" then
            g.setLineWidth(math.max(1, r2 - r1))
            g.arc("line", "open", b[1], b[2], (r1 + r2) / 2, b[5], b[6], 48)
        else
            g.arc("line", "open", b[1], b[2], r1, b[5], b[6], 48)
            g.arc("line", "open", b[1], b[2], r2, b[5], b[6], 48)
        end
    end
    for _, b in ipairs(h.beams or {}) do
        local x, y, k = b[1] + b[3] * 1500, b[2] + b[4] * 1500, math.max(0.5, (h.thick or 0) + grow)
        local ox, oy = b[4] * k, -b[3] * k
        g.polygon(mode, b[1] + ox, b[2] + oy, x + ox, y + oy, x - ox, y - oy, b[1] - ox, b[2] - oy)
    end
    for _, l in ipairs(h.lines or {}) do
        local x, y, k = l[4] * 1500, -l[3] * 1500, (h.thick or 0) + grow
        local ox, oy = l[3] * k, l[4] * k
        g.polygon(mode, l[1] - x + ox, l[2] - y + oy, l[1] + x + ox, l[2] + y + oy, l[1] + x - ox, l[2] + y - oy, l[1] - x - ox, l[2] - y - oy)
    end
end

-- The dark cone behind a block. The blast cannot reach into it.
local function shadow(b)
    local a1, a2 = b.angle - b.half, b.angle + b.half
    local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
    g.polygon("fill", 640 + b.far * c1, 84 + b.far * s1, 640 + 1500 * c1, 84 + 1500 * s1, 640 + 1500 * c2, 84 + 1500 * s2, 640 + b.far * c2, 84 + b.far * s2)
end

--- A strike on the beat. Its lanes fill with amber until the drum lands, so the
-- eye counts along with the ear. Only what is pink can hurt.
local function call(a, e, nearest)
    local t = a.time
    local u = math.max(0, math.min(1, (t - e.callTime) / (e.impactTime - e.callTime)))
    local alpha = nearest and 1 or 0.38
    if not e.rects then
        -- Slices, sticks, strings and light get thicker until the drum.
        local h = { wedges = {}, arcs = {}, lines = e.lines, thick = (e.thick or 0) * u }
        for i, w in ipairs(e.wedges or {}) do
            h.wedges[i] = { w[1], Machines.disc + (w[2] - Machines.disc) * u }
        end
        for i, b in ipairs(e.arcs or {}) do
            h.arcs[i] = { b[1], b[2], b[3], b[3] + (b[4] - b[3]) * u, b[5], b[6] }
        end
        -- Light already turns the way it will burn.
        h.beams = e.beams and Machines.shape(e, t).beams
        tint(amber, (0.16 + 0.2 * u) * alpha)
        V.slab(h, "fill")
        h.wedges, h.arcs = e.wedges, e.arcs
        h.thick = e.thick
        tint(amber, 0.1 * alpha)
        V.slab(h, "fill")
        tint(amber, (0.45 + 0.5 * u) * alpha)
        g.setLineWidth(2 + 2 * u)
        V.slab(h, "line")
        return
    end
    for _, r in ipairs(e.rects) do
        local w, h = r[3] - r[1], r[4] - r[2]
        tint(amber, 0.1 * alpha)
        g.rectangle("fill", r[1], r[2], w, h)
        tint(amber, (0.16 + 0.2 * u) * alpha)
        if e.close then
            g.rectangle("fill", r[1], r[2], w / 2 * u, h)
            g.rectangle("fill", r[3] - w / 2 * u, r[2], w / 2 * u, h)
        else
            g.rectangle("fill", r[1], e.hang and r[2] or r[4] - h * u, w, h * u)
        end
        tint(amber, (0.45 + 0.5 * u) * alpha)
        g.setLineWidth(nearest and 2 + 2 * u or 2)
        g.rectangle("line", r[1] + 2, r[2] + 2, w - 4, h - 4)
    end
end

--- The landing. Only the lane that hit the player burns brighter.
local function land(a, e)
    local t = a.time
    local u = math.max(0, 1 - (t - e.time) / math.max(0.01, e.stop - e.time))
    local shape = Machines.shape(e, t)
    if not e.rects then
        tint(pink, 0.55 + 0.4 * u)
        V.slab(shape, "fill")
        g.setColor(1, 0.9, 0.94)
        g.setLineWidth(3)
        V.slab(shape, "line")
        return
    end
    for _, r in ipairs(shape.rects) do
        local w, h = r[3] - r[1], r[4] - r[2]
        tint(pink, 0.55 + 0.4 * u)
        g.rectangle("fill", r[1], r[2], w, h)
        local hit = e.damaged and a.struck
        if hit and hit.x > r[1] - 12 and hit.x < r[3] + 12 and hit.y > r[2] - 12 and hit.y < r[4] + 12 then
            g.setColor(1, 0.95, 0.97, 0.55 * u)
            g.rectangle("fill", r[1], r[2], w, h)
        end
        g.setColor(1, 0.9, 0.94)
        if e.close then
            g.rectangle("fill", r[1], r[2], w, 4)
            g.rectangle("fill", r[1], r[4] - 4, w, 4)
        else
            g.rectangle("fill", r[1], e.hang and r[4] - 6 or r[2], w, 6)
        end
    end
end

-- The next strike glows steadily. Later ones only blink at their call.
local function announce(a, e, nearest)
    local t = a.time
    local blink = math.max(0, 1 - (t - e.callTime) / 0.28)
    local u = nearest and 1 - math.min(1, (e.time - t) / 0.9) or 0
    local alpha = math.max(0.75 * blink, nearest and 0.2 + 0.55 * u or 0)
    if alpha <= 0 then
        return
    end
    if e.kind == "voice" then
        -- Every source glows before it fires. Many can be read at once.
        local w = 1 - math.min(1, (e.time - t) / (e.voice == "siege" and 1.3 or 0.55))
        if w <= 0 then
            return
        end
        tint(amber, 0.15 + 0.65 * w * w)
        if e.voice == "siege" then
            -- The ring stands around the player before it starts to close.
            for _, b in ipairs(e.shots) do
                g.circle("fill", b.x, b.y, 3 + 5 * w)
            end
            return
        elseif e.voice == "fan" then
            -- Dashes point along the locked aim, so the shot reads as personal.
            local b = e.shots[1 + math.floor(#e.shots / 2)]
            local x, y = b.px or b.x, b.py or b.y
            local dx, dy = e.target.x - x, e.target.y - y
            local far = math.max(1, math.sqrt(dx * dx + dy * dy))
            g.setLineWidth(2)
            for d = 20, far * w, 28 do
                g.line(x + dx / far * d, y + dy / far * d, x + dx / far * (d + 12), y + dy / far * (d + 12))
            end
            g.circle("line", e.target.x, e.target.y, 30 - 10 * w)
        elseif e.voice == "stream" then
            g.setLineWidth(3)
            g.circle("line", e.muzzle.x, e.muzzle.y, 24 - 12 * w)
        end
        for _, b in ipairs(e.shots) do
            if not b.from then
                local far = 6 + 12 * w
                g.setLineWidth(e.voice == "bass" and 5 or 2.5)
                g.line(b.x, b.y, b.x + b.dx * far, b.y + b.dy * far)
            end
        end
        return
    elseif e.band and not nearest or e.kind == "wind" then
        return
    elseif e.kind == "disc" then
        tint(amber, 0.4 + 0.5 * u)
        g.setLineWidth(3)
        g.circle("line", e.disc[1], e.disc[2], e.disc[3] + 6)
    elseif e.kind == "signature" then
        if not nearest then
            return
        end
        -- The pattern draws itself small before it flies.
        tint(amber, alpha)
        for _, b in ipairs(e.shots) do
            if not b.parent then
                local far = e.from and (14 + 40 * u) * (b.pace or 1) or 10 + 22 * u
                g.circle("fill", (b.px or b.x) + b.dx * far, (b.py or b.y) + b.dy * far, b.from and 1.6 or 3.2)
            end
        end
    elseif e.from then
        -- The ring closes in on its source and lets go on the beat.
        local d = e.from
        tint(amber, alpha)
        g.setLineWidth(3)
        g.circle("line", d[1], d[2], d[3] + 8 + 40 * (1 - u))
    elseif e.kind == "hat" then
        tint(amber, alpha)
        g.setLineWidth(3)
        for _, b in ipairs(e.shots) do
            g.line(b.x, 76, b.x, 92 + 16 * u)
        end
    elseif e.wedges or e.lines or e.band then
        if nearest then
            tint(amber, 0.16 * alpha)
            V.slab(e, "fill")
            tint(amber, 0.8 * alpha)
            g.setLineWidth(2)
            V.slab(e, "line")
        end
    elseif e.spot then
        -- The rim of the light gathers before the flash.
        if nearest then
            local x, y = Route.at(e.route, t)
            tint(amber, 0.5 + 0.5 * u)
            g.setLineWidth(3 + 5 * u)
            g.circle("line", x, y, e.spot + 60 * (1 - u))
        end
    elseif e.blocks then
        -- Drawn with the speaker, because the blocks stay on the stage.
        return
    elseif e.beams then
        -- Thin light already turns the way the beam will burn.
        if nearest then
            local h = Machines.shape(e, t)
            g.setLineWidth(1.5 + 2 * u)
            tint(amber, 0.25 + 0.65 * u)
            for _, b in ipairs(h.beams) do
                g.line(b[1], b[2], b[1] + 1500 * b[3], b[2] + 1500 * b[4])
            end
            h.thick = e.thick
            tint(amber, 0.1 * alpha)
            V.slab(h, "fill")
        end
    elseif e.gate then
        -- The gate opens in the right wall before it takes off.
        tint(amber, 0.25 + 0.7 * u)
        for _, r in ipairs(e.rects) do
            g.rectangle("fill", 1206 - 14 * u, r[2], 10, r[4] - r[2])
        end
    elseif e.rects then
        -- Two overlapping outlines are unreadable. Later strikes only mark their exit.
        for _, r in ipairs(nearest and e.rects or {}) do
            tint(amber, 0.2 * alpha)
            g.rectangle("fill", r[1], r[2], r[3] - r[1], r[4] - r[2])
            tint(amber, alpha)
            g.setLineWidth(2)
            g.rectangle("line", r[1], r[2], r[3] - r[1], r[4] - r[2])
        end
    elseif e.kind == "hunter" then
        local x, y = e.emitter.x, e.emitter.y
        for _, b in ipairs(e.shots) do
            tint(amber, 0.35 + 0.5 * u)
            g.setLineWidth(2)
            g.line(x, y, x + b.dx * (40 + 70 * u), y + b.dy * (40 + 70 * u))
        end
        g.circle("line", x, y, 14 + 20 * (1 - u))
    elseif e.support and e.emitter then
        local x, y = e.emitter.x, e.emitter.y
        tint(amber, 0.35 + 0.5 * u)
        g.setLineWidth(1 + 2 * u)
        local dx, dy = e.target.x - x, e.target.y - y
        g.line(x, y, x + 3 * dx, y + 3 * dy)
        g.circle("line", e.target.x, e.target.y, 8 + 22 * (1 - u))
    end
end

local function strike(a, e)
    if e.disc or e.held then
        return
    end
    local h = sim.shape(a.chart, e, a.time)
    local u = math.max(0, 1 - (a.time - e.time) / math.max(0.01, e.stop - e.time))
    if h.spot then
        -- Everything outside the light burns for a moment.
        g.stencil(function()
            g.circle("fill", h.spot[1], h.spot[2], h.spot[3])
        end, "replace", 1)
        g.setStencilTest("equal", 0)
        tint(pink, 0.25 + 0.5 * u)
        g.rectangle("fill", 64, 72, 1152, 576)
        g.setStencilTest()
        g.setColor(1, 0.92, 0.95, 0.6 + 0.4 * u)
        g.setLineWidth(4)
        g.circle("line", h.spot[1], h.spot[2], h.spot[3])
        return
    elseif h.blocks then
        g.stencil(function()
            for _, b in ipairs(h.blocks) do
                shadow(b)
            end
        end, "replace", 1)
        g.setStencilTest("equal", 0)
        tint(pink, 0.25 + 0.45 * u)
        g.circle("fill", 640, 84, h.front)
        g.setColor(1, 0.92, 0.95, 0.5 * u)
        g.setLineWidth(5)
        for k = 1, 4 do
            g.circle("line", 640, 84, math.max(1, h.front - 130 * k * (1.2 - u)))
        end
        g.setStencilTest()
        return
    end
    if h.wedges or h.lines or h.band or h.beams or h.arcs then
        tint(pink, 0.32 + 0.4 * u)
        V.slab(h, "fill")
        tint(pink)
        g.setLineWidth(3)
        V.slab(h, "line")
        g.setColor(1, 0.9, 0.94, 0.9)
        g.setLineWidth(5)
        for _, w in ipairs(h.wedges or {}) do
            g.arc("line", "open", 640, 360, w[2] - 3, w[1] - pi / Machines.slices, w[1] + pi / Machines.slices, 10)
        end
        for _, b in ipairs(h.arcs or {}) do
            g.arc("line", "open", b[1], b[2], b[4] - 3, b[5], b[6], 48)
        end
        if h.band then
            local b = h.band
            g.arc("line", "open", b[1], b[2], b[4] - 3, b[5] + b[6], b[5] + 2 * pi - b[6], 72)
        end
        for _, b in ipairs(h.beams or {}) do
            g.line(b[1], b[2], b[1] + 1500 * b[3], b[2] + 1500 * b[4])
        end
        for _, l in ipairs(h.lines or {}) do
            g.line(l[1] - l[4] * 1500, l[2] + l[3] * 1500, l[1] + l[4] * 1500, l[2] - l[3] * 1500)
        end
        return
    end
    if e.gate then
        -- The wall trails light behind it and burns at the edge of its gate.
        for i, r in ipairs(h.rects) do
            for k = 1, r[4] - r[2] > 4 and 5 or 0 do
                tint(pink, 0.13 - 0.02 * k)
                g.rectangle("fill", r[3] + 16 * (k - 1), r[2], 16, r[4] - r[2])
            end
            if r[4] - r[2] > 4 then
                tint(pink, 0.8)
                g.rectangle("fill", r[1], r[2], r[3] - r[1], r[4] - r[2])
                g.setColor(1, 0.92, 0.95)
                g.rectangle("fill", r[1], r[2], 4, r[4] - r[2])
                g.rectangle("fill", r[1] - 5, i == 1 and r[4] - 6 or r[2], r[3] - r[1] + 10, 6)
            end
        end
        return
    end
    for _, r in ipairs(h.rects) do
        tint(pink, 0.32 + 0.4 * u)
        g.rectangle("fill", r[1], r[2], r[3] - r[1], r[4] - r[2])
        tint(pink)
        g.setLineWidth(3)
        g.rectangle("line", r[1], r[2], r[3] - r[1], r[4] - r[2])
        if e.kind == "bars" then
            g.setColor(1, 0.9, 0.94)
            g.rectangle("fill", r[1], e.hang and r[4] - 5 or r[2], r[3] - r[1], 5)
        end
    end
end

local body = {}
-- Every machine leans the way the melody pushes its shots.
local function lean(a)
    return a.chart.features.turn and sim.value(a.chart, "turn", a.time) or 0
end
-- In the second part of a scene both sides work against each other.
local function split(a, scene)
    local level = 1
    for _, part in ipairs(scene.parts or {}) do
        level = a.time >= part.time and part.level or level
    end
    return level == 2
end
function body.turntable(a, scene, size, pulse)
    local t = a.time
    local r = Machines.disc * size
    -- The whole room is the record. Its slices play the mix between strikes,
    -- and it turns the way the melody is about to lead.
    for i = 0, Machines.slices - 1 do
        local u = 2 * pi * (i + 0.5) / Machines.slices
        local h = sim.value(a.chart, i % 2 == 0 and "vocals" or "other", t)
        g.setColor(0.62, 0.5, 1, 0.1 + 0.16 * h)
        g.arc("fill", 640, 360, (Machines.disc + 14 + 120 * h) * size, u - pi / 12 + 0.03, u + pi / 12 - 0.03, 8)
    end
    g.setLineWidth(1)
    for i = 1, 9 do
        g.setColor(0.62, 0.5, 1, 0.07 + 0.08 * pulse)
        g.circle("line", 640, 360, (Machines.disc + 58 * i) * size)
    end
    g.setColor(0.03, 0.02, 0.07, 0.96)
    g.circle("fill", 640, 360, r + 5)
    local hot = false
    for _, e in ipairs(a.active) do
        hot = hot or e.disc and e.machine == "turntable" and t >= e.time
    end
    for i = 1, 5 do
        g.setColor(0.62, 0.5, 1, 0.22 + 0.3 * pulse)
        g.setLineWidth(1)
        g.circle("line", 640, 360, r * (0.45 + 0.1 * i))
    end
    tint(hot and pink or { 0.62, 0.5, 1 })
    g.setLineWidth(3)
    g.circle("line", 640, 360, r + 2 + 5 * pulse)
    g.push()
    g.translate(640, 360)
    g.rotate(sim.value(a.chart, "lead", t) / 60)
    for i = 0, 1 do
        g.setColor(1, 1, 1, 0.12)
        g.arc("fill", 0, 0, r * 0.95, i * pi, i * pi + 0.35)
    end
    tint(hot and pink or { 0.62, 0.5, 1 }, 0.9)
    g.circle("fill", 0, 0, r * 0.34)
    g.setColor(1, 1, 1)
    g.rectangle("fill", r * 0.12, -2, r * 0.16, 4)
    g.circle("fill", 0, 0, 4)
    g.pop()
    -- The arm drops onto the record as the machine wakes up.
    g.push()
    g.translate(640 + 112, 360 - 104)
    g.rotate(2.1 + 0.35 * size + 0.03 * pulse + 0.16 * lean(a))
    g.setColor(0.82, 0.8, 1, 0.9 * size)
    g.setLineWidth(5)
    g.line(0, 0, 88, 0, 104, 12)
    g.circle("fill", 0, 0, 10)
    g.pop()
end
function body.drumkit(a, scene, size, pulse)
    local t, hit = a.time, {}
    for _, e in ipairs(a.active) do
        if e.machine == "drumkit" and Machines.drums[e.kind] and t >= e.time then
            hit[e.kind] = math.max(hit[e.kind] or 0, 1 - (t - e.time) / 0.22)
        end
    end
    -- The other drums only play along.
    for name in pairs(Machines.drums) do
        hit[name] = math.max(hit[name] or 0, 0.45 * sim.value(a.chart, name, t))
    end
    g.push()
    g.translate(12 * lean(a), 0)
    for name, d in pairs(Machines.drums) do
        local u = math.max(hit[name] or 0, 0)
        local r = d[3] * size * (1 + 0.05 * pulse + 0.22 * u)
        g.setColor(0.05 + 0.35 * u, 0.03, 0.13 + 0.1 * u, 0.96)
        g.circle("fill", d[1], d[2], r)
        g.setColor(0.62 + 0.38 * u, 0.5 - 0.2 * u, 1 - 0.4 * u)
        g.setLineWidth(4)
        g.circle("line", d[1], d[2], r)
        g.setLineWidth(1.5)
        if name == "hat" then
            for k = 1, 3 do
                g.circle("line", d[1], d[2], r * k / 4)
            end
        else
            g.circle("line", d[1], d[2], r * 0.78)
            for k = 0, 7 do
                local c, n = math.cos(k * pi / 4), math.sin(k * pi / 4)
                g.line(d[1] + r * 0.86 * c, d[2] + r * 0.86 * n, d[1] + r * 1.08 * c, d[2] + r * 1.08 * n)
            end
        end
        if name == "kick" then
            g.circle("fill", d[1], d[2], r * (0.18 + 0.3 * u))
        end
    end
    g.pop()
end
function body.equalizer(a, scene, size, pulse)
    local w = 1152 / Machines.columns
    for i = 0, Machines.columns - 1 do
        local x = 64 + i * w
        local h = 46 * size * (0.15 + 0.85 * sim.value(a.chart, Machines.keys[i + 1], a.time))
        for j = 0, math.floor(h / 8) do
            g.setColor(0.62, 0.5, 1, 0.5 - 0.05 * j)
            g.rectangle("fill", x + 10, 638 - 8 * j, w - 20, 5)
        end
        g.setColor(0.62, 0.5, 1, 0.12)
        g.line(x, 72, x, 648)
    end
end

--- The neck of a guitar. Strings ring with the song and swing when plucked.
function body.strings(a, scene, size, pulse)
    local t = a.time
    local loud = sim.value(a.chart, "other", t)
    for i, y in ipairs(Machines.strings) do
        local swing = 2.5 * loud
        for _, e in ipairs(a.active) do
            for _, l in ipairs(e.kind == "string" and e.lines or {}) do
                if l[2] == y then
                    if t < e.time then
                        local u = math.max(0, 1 - (e.time - t) / 0.9)
                        swing = math.max(swing, 7 * u)
                    else
                        swing = math.max(swing, 16 * (1 - (t - e.time) / e.hold))
                    end
                end
            end
        end
        local line = {}
        for k = 0, 48 do
            local u = k / 48
            line[#line + 1] = 64 + 1152 * u * size
            line[#line + 1] = y - 14 * lean(a) * math.sin(math.pi * u) + swing * math.sin(math.pi * u) * math.sin(3 * math.pi * u + 40 * t + i)
        end
        g.setColor(0.72, 0.62, 1, (0.35 + 0.3 * loud) * size)
        g.setLineWidth(1 + 0.45 * i)
        g.line(line)
    end
    g.setColor(0.62, 0.5, 1, 0.1 * size)
    g.setLineWidth(3)
    for i = 1, 7 do
        g.line(64 + 1152 * (1 - 0.86 ^ i) * 1.35, 72, 64 + 1152 * (1 - 0.86 ^ i) * 1.35, 648)
    end
    -- The sound hole at the wall is where the signature comes from.
    g.setColor(0.03, 0.02, 0.07, 0.96)
    g.circle("fill", 100, 360, 30 * size)
    g.setColor(0.72, 0.62, 1, 0.8)
    g.setLineWidth(3)
    g.circle("line", 100, 360, (30 + 4 * pulse) * size)
end

--- Stage lamps on a truss. Their cones follow the coming beams.
function body.lasers(a, scene, size, pulse)
    local t, light = a.time, sim.value(a.chart, "vocals", a.time)
    g.setColor(0.62, 0.5, 1, 0.45 * size)
    g.setLineWidth(3)
    g.line(64, 76, 1216, 76)
    g.setLineWidth(1)
    for x = 64, 1184, 32 do
        g.line(x, 76, x + 16, 90, x + 32, 76)
    end
    g.line(64, 90, 1216, 90)
    local aim, burning = {}, {}
    for _, e in ipairs(a.active) do
        if e.beams and (t >= e.time or e.time - t < 0.9) then
            for i, b in ipairs(Machines.shape(e, t).beams) do
                aim[b[1]] = aim[b[1]] or b
                burning[b[1]] = burning[b[1]] or t >= e.time and i
            end
        end
    end
    for i, x in ipairs(Machines.lamps) do
        local b = aim[x] or { x, 72, 0.45 * lean(a) * (split(a, scene) and (i < 3 and -1 or i > 3 and 1 or 0) or 1), 1 }
        g.push()
        g.translate(x, 84)
        g.rotate(math.atan2(b[4], b[3]))
        g.setColor(0.62, 0.5, 1, (0.04 + 0.07 * light) * size)
        g.polygon("fill", 0, 0, 640, -110, 640, 110)
        g.setColor(0.1, 0.08, 0.2, size)
        g.polygon("fill", -16, -13, 18, -18, 18, 18, -16, 13)
        tint(burning[x] and pink or { 0.72, 0.62, 1 }, size)
        g.setLineWidth(3)
        g.polygon("line", -16, -13, 18, -18, 18, 18, -16, 13)
        g.ellipse("fill", 18, 0, 4, 12 + 3 * pulse)
        g.pop()
    end
end

--- One huge cone fills with air before it blows. Blocks rise with the warning,
-- stand for one blow and break under it.
function body.cover(a, scene, size, pulse)
    local t, charge, blow = a.time, 0, 0
    local following
    for _, e in ipairs(a.active) do
        if e.blocks then
            if t < e.time then
                following = (not following or e.time < following.time) and e or following
            else
                blow = math.max(blow, 1 - (t - e.time) / e.hold)
            end
        end
    end
    charge = following and math.max(0, 1 - (following.time - t) / 0.9) or 0
    for _, e in ipairs(a.active) do
        if e.blocks then
            local grow = math.min(1, (t - e.callTime) / 0.35)
            local solid = t >= e.time or e == following
            for _, b in ipairs(e.blocks) do
                local c, s, wide = math.cos(b.angle), math.sin(b.angle), b.far * math.tan(b.half) * grow
                if solid and t < e.time then
                    g.setColor(0.72, 0.62, 1, 0.05 + 0.13 * charge)
                    shadow(b)
                end
                g.push()
                g.translate(640 + (b.far - 16) * c, 84 + (b.far - 16) * s)
                g.rotate(b.angle)
                g.setColor(0.16, 0.12, 0.32, solid and 1 or 0.35)
                g.rectangle("fill", -16, -wide, 32, 2 * wide, 4)
                g.setColor(0.86, 0.8, 1, solid and 1 or 0.45)
                g.setLineWidth(3)
                g.rectangle("line", -16, -wide, 32, 2 * wide, 4)
                if t >= e.time then
                    -- It cracks while it holds the blast back.
                    g.setColor(1, 1, 1)
                    for k = -2, 2 do
                        local y = wide * k / 2.6
                        g.line(-16, y, -3, y + 9 * math.sin(b.seed + k), 6, y - 6, 16, y + 5)
                    end
                end
                g.pop()
            end
        end
    end
    local r = 62 * size * (1 + 0.1 * charge + 0.25 * blow + 0.04 * pulse)
    g.setColor(0.05, 0.03, 0.13, 0.98)
    g.circle("fill", 640, 84, r + 8)
    tint(blow > 0 and pink or charge > 0.05 and { 0.62 + 0.38 * charge, 0.5 + 0.24 * charge, 1 - 0.74 * charge } or { 0.62, 0.5, 1 })
    g.setLineWidth(5)
    g.circle("line", 640, 84, r + 6)
    g.setLineWidth(2)
    for k = 1, 4 do
        g.circle("line", 640, 84, r * (0.25 + 0.17 * k) * (1 - 0.08 * charge))
    end
    g.circle("fill", 640, 84, r * (0.2 + 0.12 * blow))
end

--- Darkness with one light. The light is the only thing that shows the stage.
function body.spot(a, scene, size)
    local t = a.time
    local x, y = Route.at(a.chart.plan.route, t)
    local r = Machines.glow(a.chart, a.chart.plan.profile.difficulty)
    g.stencil(function()
        g.circle("fill", x, y, r)
    end, "replace", 1)
    g.setStencilTest("equal", 0)
    g.setColor(0, 0, 0.02, 0.72 * size)
    g.rectangle("fill", 64, 72, 1152, 576)
    g.setStencilTest()
    g.setColor(0.85, 0.82, 1, 0.07 * size)
    g.polygon("fill", 640 - 14, 72, 640 + 14, 72, x + r, y, x - r, y)
    g.setColor(0.85, 0.82, 1, (0.1 + 0.07 * sim.value(a.chart, "vocals", t)) * size)
    g.circle("fill", x, y, r)
    g.setColor(0.9, 0.88, 1, 0.6 * size)
    g.setLineWidth(2)
    g.circle("line", x, y, r)
end

--- The room flies to the right: light streams by, faster with every beat.
function body.rush(a, scene, size, pulse)
    local far = 540 * sim.value(a.chart, "flowClock", a.time)
    for i = 1, 70 do
        local depth = 0.35 + 0.65 * ((i * 37) % 100) / 100
        local x = 1216 - (far * depth * 1.5 + i * 211) % 1152
        local y = 84 + (i * i * 53) % 552
        local long = (40 + 110 * depth) * (0.6 + 0.8 * pulse) * size
        g.setColor(0.62, 0.55, 1, 0.1 + 0.24 * depth * size)
        g.setLineWidth(1 + 1.6 * depth)
        g.line(x, y, math.min(1216, x + long), y)
    end
    for k = 0, 8 do
        -- Pylons on the floor and ceiling give the speed a scale.
        local x = 1216 - (far + 144 * k) % 1296
        if x > 64 then
            g.setColor(0.62, 0.5, 1, 0.5 * size)
            g.rectangle("fill", x, 72, 8, 16 + 10 * pulse)
            g.rectangle("fill", x, 632 - 10 * pulse, 8, 16 + 10 * pulse)
        end
    end
end

-- A loudspeaker with wings. The cone swells before it fires.
local function tweeter(a, x, y, charge, alpha)
    local p = a.player
    g.push()
    g.translate(x, y)
    g.rotate(math.atan2(p.y - y, p.x - x))
    g.scale(1.35 + 0.2 * charge)
    g.setColor(0.24 + 0.3 * charge, 0.14 + 0.14 * charge, 0.46 - 0.3 * charge, alpha)
    g.polygon("fill", -16, -10, 0, -18, 14, -22, 14, 22, 0, 18, -16, 10)
    g.setColor(0.62 + 0.38 * charge, 0.5 + 0.24 * charge, 1 - 0.7 * charge, alpha)
    g.setLineWidth(3)
    g.polygon("line", -16, -10, 0, -18, 14, -22, 14, 22, 0, 18, -16, 10)
    g.line(-4, -18, -22, -30 - 5 * math.sin(a.time * 14))
    g.line(-4, 18, -22, 30 + 5 * math.sin(a.time * 14))
    g.setColor(1, 0.9 + 0.1 * charge, 1 - 0.5 * charge, alpha)
    g.ellipse("fill", 15, 0, 4 + 5 * charge, 13 + 3 * charge)
    g.pop()
end
local function swarm(a, e)
    local t = a.time
    local armed = t >= e.time
    local closing = e.center and math.max(0, 1 - (e.burst - t) / 0.9) or 0
    if closing > 0 then
        tint(amber, 0.3 + 0.6 * closing)
        g.setLineWidth(2 + 2 * closing)
        g.circle("line", e.center.x, e.center.y, 150 - 90 * closing)
    end
    for i, b in ipairs(e.rays) do
        local size = (1.05 + 0.25 * sim.value(a.chart, "pulse", t) + 0.3 * closing * math.sin(60 * t + i)) / 3
        if armed then
            g.setColor(1, 1, 1)
        else
            local grow = math.max(0, 1 - (e.time - t) / 0.9)
            g.setColor(1, 0.8, 0.45, 0.2 + 0.5 * grow)
        end
        g.draw(sprites.boid, b.x, b.y, b.angle, size, size, 72, 72)
    end
end
local function minions(a, scene)
    local t, charge = a.time, {}
    for _, e in ipairs(a.active) do
        if e.swarm then
            if t < e.burst then
                swarm(a, e)
            end
        elseif e.support and e.emitter and e.kind == "aimed" then
            local power = t < e.time and math.max(0, 1 - (e.time - t) / 0.9) or math.max(0, 1 - (t - e.time) / 0.2)
            if e.visitor then
                local fade = math.min(1, (t - e.callTime) / 0.25, (e.time + 0.5 - t) / 0.3)
                if fade > 0 then
                    tweeter(a, e.emitter.x, e.emitter.y, power, fade)
                end
            else
                charge[e.post] = math.max(charge[e.post] or 0, power)
            end
        end
    end
    local posts = a.posts and a.posts.scene == scene and t < scene.clear and a.posts or {}
    for i, u in ipairs(posts) do
        if not u.down then
            tweeter(a, u.x or -100, u.y, charge[i] or 0, 1)
        end
    end
end

--- The arena closes in from every side. Its edge is as tense as the song.
local function room(a)
    local w = sim.value(a.chart, "walls", a.time)
    local x, y, wide, high = 64 + w, 72 + w, 1152 - 2 * w, 576 - 2 * w
    g.setColor(0.035, 0.02, 0.1, 0.94)
    g.rectangle("fill", 64, 72, 1152, w)
    g.rectangle("fill", 64, 648 - w, 1152, w)
    g.rectangle("fill", 64, y, w, high)
    g.rectangle("fill", 1216 - w, y, w, high)
    local bass = sim.value(a.chart, "bass", a.time)
    for i = 0, 35 do
        local h = w * (0.25 + 0.6 * bass * (0.6 + 0.4 * math.sin(2.1 * i + 3 * a.time)))
        g.setColor(0.62, 0.5, 1, 0.3)
        g.rectangle("fill", 68 + 32 * i, y - h, 24, h)
        g.rectangle("fill", 68 + 32 * i, y + high, 24, h)
    end
    g.setColor(0.72, 0.6, 1, 0.45 + 0.5 * w / 60)
    g.setLineWidth(2 + 2 * bass)
    g.rectangle("line", x, y, wide, high, 6)
end

--- The voice leaves a ribbon of light. A thread ties it to a ship that rides it.
local function voice(a)
    local t, c = a.time, a.chart
    local x, y, alpha = Ribbon.at(c, t, sim.value)
    if alpha <= 0.02 then
        return
    end
    local loud = sim.value(c, "voice", t) * (0.6 + 0.6 * sim.value(c, "vocals", t))
    local px, py = x, y
    for k = 1, 26 do
        local qx, qy, qa = Ribbon.at(c, t - 0.04 * k, sim.value)
        if qa <= 0.02 then
            break
        end
        local u = 1 - k / 27
        g.setColor(0.66, 0.9, 1, 0.55 * u * alpha)
        g.setLineWidth(1 + 15 * u * loud)
        g.line(px, py, qx, qy)
        px, py = qx, qy
    end
    local near = a.riding and t - a.riding < 0.1
    g.setColor(0.66, 0.9, 1, (near and 0.5 or 0.1) * alpha)
    g.setLineWidth(2)
    g.circle("line", x, y, Ribbon.near)
    if near then
        g.line(x, y, a.player.x, a.player.y)
    end
    -- Never white: white cores belong to shots and to the ship.
    g.setColor(0.4, 0.75, 1, 0.8 * alpha)
    g.circle("fill", x, y, 4 + 4 * loud)
end

-- Where cracks spread from, and how far they reach.
local hearts = {
    turntable = { 640, 360, 88 },
    equalizer = { 640, 640, 150 },
    strings = { 100, 360, 150 },
    lasers = { 640, 84, 130 },
}
local function heart(scene)
    if scene.machine == "drumkit" then
        local x, y, r = Machines.origin("drumkit")
        return { x, y, 1.35 * r }
    end
    return hearts[scene.machine] or { 640, 84, 110 }
end

--- Where the machine is hit. It stays inside the room while the walls close in.
local function target(a, scene)
    local h = heart(scene)
    local inset = a.chart.features.walls and sim.value(a.chart, "walls", a.time) or 0
    return { math.max(78 + inset, math.min(1202 - inset, h[1])), math.max(84 + inset, math.min(636 - inset, h[2])), h[3] }
end

--- Grazed shots wait in mint, fly home on the beat and burst on the machine.
local function returns(a, scene)
    local h, t = target(a, scene), a.time
    for _, r in ipairs(a.returns or {}) do
        local u = math.max(0, math.min(1, (t - r.go) / (r.land - r.go)))
        local wait = math.min(1, (t - r.time) / 0.15)
        local size = 7 + 1.5 * r.worth
        local last = math.max(0, u - 0.3)
        local x, y = r.x + (h[1] - r.x) * u * u, r.y + (h[2] - r.y) * u * u
        if u > 0 then
            tint(mint, 0.4)
            g.setLineWidth(1.4 * size)
            g.line(r.x + (h[1] - r.x) * last * last, r.y + (h[2] - r.y) * last * last, x, y)
        else
            -- A ring closes until it takes off.
            tint(mint, 0.7 * wait)
            g.setLineWidth(2)
            g.circle("line", x, y, size + 14 * math.min(1, (r.go - t) / math.max(0.1, r.go - r.time)))
        end
        tint(mint, 0.9)
        g.circle("fill", x, y, size)
    end
    local w = a.landed
    if w and t - w.time < 0.4 then
        local u = (t - w.time) / 0.4
        tint(mint, 0.9 * (1 - u))
        g.setLineWidth(w.double and 7 or 4)
        g.circle("line", h[1], h[2], (w.double and 70 or 34) * math.sqrt(u) + 10)
    end
end

--- A thin ring on the machine empties as it takes damage. It opens in mint
-- while the machine rests, because hits count twice then.
local function durability(a, scene, size)
    local n, need = Power.cracks(a)
    local h = target(a, scene)
    local r = scene.machine == "turntable" and Machines.disc + 14 or scene.machine == "drumkit" and h[3] / 1.35 + 12 or 46
    -- Machines on the edge only have half a ring inside the room.
    local from, span = -pi / 2, 2 * pi
    if scene.machine == "lasers" then
        from, span = 0, pi
    elseif scene.machine == "equalizer" then
        from, span = pi, pi
    end
    local left, open = math.max(0, 1 - n / need), Power.open(a, a.time)
    g.setLineWidth(3)
    g.setColor(0.5, 0.45, 0.8, 0.25 * size)
    g.arc("line", "open", h[1], h[2], r, from, from + span, 48)
    if open then
        tint(mint, 0.85 * size)
        g.setLineWidth(5)
    else
        g.setColor(0.86, 0.8, 1, 0.8 * size)
    end
    if left > 0 then
        g.arc("line", "open", h[1], h[2], r, from, from + span * left, 48)
    end
end

--- The machine cracks at one third, two thirds and when it is beaten.
local function cracks(a, scene, size, pulse)
    local n, need = Power.cracks(a)
    local stage = math.floor(3 * math.min(n, need) / need)
    if stage < 1 then
        return
    end
    local h, full = heart(scene), n >= need
    local new = a.cracked and math.max(0, 1 - (a.time - a.cracked) / 0.6) or 0
    local count = 3 * stage
    -- Wide machines crack in several places along their body.
    local spots = scene.machine == "equalizer" and { 640, 208, 1072, 424, 856 } or scene.machine == "lasers" and Machines.lamps
    for i = 1, count do
        local u = 2.4 * i + 0.7
        if spots then
            h = { spots[1 + (i - 1) % #spots], h[2], 62 }
        elseif scene.machine == "strings" then
            h = { 92, Machines.strings[1 + (i - 1) % #Machines.strings], 55 }
        end
        local x, y = h[1] + 0.12 * h[3] * math.cos(u), h[2] + 0.12 * h[3] * math.sin(u)
        local line = { x, y }
        for k = 1, 4 do
            local bend = u + 0.5 * math.sin(5 * i + 2.3 * k)
            x, y = x + 0.22 * h[3] * math.cos(bend), y + 0.22 * h[3] * math.sin(bend)
            line[#line + 1], line[#line + 2] = x, y
        end
        g.setColor(0.03, 0, 0.08, 0.9 * size)
        g.setLineWidth(7)
        g.line(line)
        g.setColor(1, 1, 1, size * math.min(1, (full and 0.65 + 0.35 * pulse or 0.5) + new))
        g.setLineWidth(full and 3 or 2)
        g.line(line)
    end
end

--- A trapped enemy bursts, and a cracked machine falls apart.
local function wreck(a)
    local w = a.trapped
    if w and a.time - w.time < 0.7 then
        local u = (a.time - w.time) / 0.7
        for k = 0, 2 do
            tint(mint, (1 - u) * (1 - 0.3 * k))
            g.setLineWidth(6 - k)
            g.circle("line", w.x, w.y, math.max(1, 190 * math.sqrt(u) - 26 * k))
        end
        for i = 1, 12 do
            local c, s = math.cos(2.4 * i), math.sin(2.4 * i)
            local far = (60 + 110 * (i % 3) / 2) * math.sqrt(u)
            g.setColor(0.8, 0.7, 1, 1 - u)
            g.push()
            g.translate(w.x + far * c, w.y + far * s)
            g.rotate(5 * u + i)
            g.polygon("fill", -9, -5, 10, 0, -4, 8)
            g.pop()
        end
        label(19, "TRAP  +" .. w.points, math.max(80, math.min(1040, w.x - 80)), w.y - 74 - 20 * u, { mint[1], mint[2], mint[3], 1 - u }, 160)
    end
    local t = a.broken and a.time - a.broken or 9
    if t < 2.2 then
        local h, u = heart(a.chart.plan.last), t / 2.2
        g.setColor(1, 1, 1, 0.5 * math.max(0, 1 - t / 0.25))
        g.rectangle("fill", 64, 72, 1152, 576)
        for k = 0, 2 do
            g.setColor(1, 0.97, 1, 0.8 * math.max(0, 1 - 1.4 * u))
            g.setLineWidth(8 - 2 * k)
            g.circle("line", h[1], h[2], math.max(1, (900 - 150 * k) * math.sqrt(u)))
        end
        for i = 1, 34 do
            local c, s = math.cos(2.4 * i), math.sin(2.4 * i)
            local far = 0.4 * h[3] + (190 + 90 * (i % 5)) * (1 - (1 - u) ^ 2)
            local big = 10 + 6 * (i % 4)
            g.push()
            g.translate(h[1] + far * c, h[2] + far * s + 160 * u * u)
            g.rotate((3 + i % 4) * u + i)
            g.setColor(0.2, 0.14, 0.42, 1 - u)
            g.polygon("fill", -big, -0.5 * big, big, 0, -0.4 * big, 0.8 * big)
            g.setColor(0.86, 0.8, 1, 1 - u)
            g.setLineWidth(2)
            g.polygon("line", -big, -0.5 * big, big, 0, -0.4 * big, 0.8 * big)
            g.pop()
        end
        label(36, "MACHINE BROKEN", 340, 180, { 1, 1, 1, math.min(1, 3 - 3 * u) }, 600)
        label(19, "+3000", 340, 232, { mint[1], mint[2], mint[3], math.min(1, 3 - 3 * u) }, 600)
    end
end

--- The song opens up: a wave of light leaves the ship, breaks on the machine and
-- carries every shot away to the score.
local function blast(a)
    local b = a.blast
    local t = b and a.time - b.time or 9
    if t > 1.3 then
        return
    end
    local scene = require("music_run.orchestra").scene(a.chart.plan, b.time)
    local h, k = heart(scene), b.power / 100
    if t < 0.5 then
        local u = t / 0.5
        g.setColor(0.8, 1, 0.95, (0.08 + 0.18 * k) * (1 - u) ^ 2)
        g.rectangle("fill", 64, 72, 1152, 576)
        for i = 0, 2 do
            tint(mint, (0.35 + 0.6 * k) * (1 - u) * (1 - 0.3 * i))
            g.setLineWidth((4 + 10 * k) * (1 - 0.25 * i))
            g.circle("line", b.x, b.y, 20 + (1100 - 140 * i) * u)
        end
        if k > 0.05 then
            -- The power itself, as thick as the player made it.
            local from = math.max(0, 3 * u - 2)
            local to = math.min(1, 3 * u)
            tint(mint, 0.9 * (1 - u))
            g.setLineWidth(4 + 26 * k)
            g.line(b.x + (h[1] - b.x) * from, b.y + (h[2] - b.y) * from, b.x + (h[1] - b.x) * to, b.y + (h[2] - b.y) * to)
        end
    end
    for i, s in ipairs(b.shots) do
        -- Each one blinks on its place and then flies to the score.
        local u = math.max(0, math.min(1, (t - 0.1 - 0.25 * (i % 7) / 7) / 0.7))
        if u < 1 then
            local w = u * u
            local x, y = s.x + (1190 - s.x) * w, s.y + (60 - s.y) * w
            tint(mint, 0.95 - 0.4 * u)
            g.circle("fill", x, y, 7 - 3.5 * u)
            tint(mint, 0.3 * (1 - u))
            g.circle("line", s.x, s.y, 9 + 26 * u)
        end
    end
    if k > 0.05 then
        label(24, string.format("POWER  %d%%", b.power), 440, 300, { mint[1], mint[2], mint[3], math.min(1, 2.6 - 2 * t) }, 400)
    end
end

--- A full Flow ring paid for one hit. The shield bursts outward.
function V.power(a)
    wreck(a)
    blast(a)
    local w = a.rescued
    if w and a.time - w.time < 0.5 then
        local u = (a.time - w.time) / 0.5
        for k = 0, 2 do
            tint(mint, (1 - u) * (1 - 0.3 * k))
            g.setLineWidth(7 - 2 * k)
            g.circle("line", w.x, w.y, math.max(1, 230 * math.sqrt(u) - 22 * k))
        end
        label(19, "SAVED", w.x - 60, w.y - 64 - 20 * u, { mint[1], mint[2], mint[3], 1 - u }, 120)
    end
end

function V.scene(a)
    V.warm()
    local t = a.time
    local scene = require("music_run.orchestra").scene(a.chart.plan, t)
    if not scene then
        return
    end
    local pulse = sim.value(a.chart, "pulse", t)
    -- Dim the scenery while a machine is performing.
    -- The room wakes up with the song: dark and slow, then bright and fast.
    local heat = sim.value(a.chart, "heat", t)
    g.setColor(0.01, 0.01, 0.04, (t < scene.clear and 0.7 or 0.5) - 0.28 * heat)
    g.rectangle("fill", 64, 72, 1152, 576)
    local nearest = {}
    for _, e in ipairs(a.active) do
        if e.machine and t < e.time and e.kind ~= "disc" then
            nearest[e.machine] = math.min(nearest[e.machine] or math.huge, e.time)
        end
    end
    for _, e in ipairs(a.active) do
        if e.swarm or e.steps then
            -- Drawn later, on top of the scenery.
        elseif e.show and t < e.time then
            gather(a, e)
        elseif e.machine and t < e.time then
            announce(a, e, e.gate or e.time == nearest[e.machine])
        elseif e.machine and not e.shots then
            strike(a, e)
        end
    end
    local nextScene = a.chart.plan.scenes[scene.index + 1]
    local rise = nextScene and nextScene.heat - scene.heat or 0
    local off = nextScene and nextScene.special == "rush"
    if (rise > 0.18 or off) and t > scene.clear then
        -- Hold your breath: the light goes out before the song opens up.
        g.setColor(0, 0, 0.02, 0.75 * (t - scene.clear) / math.max(0.2, scene.stop - scene.clear))
        g.rectangle("fill", 64, 72, 1152, 576)
    end
    local before = a.chart.plan.scenes[scene.index - 1]
    if before and scene.heat - before.heat > 0.18 and t - scene.time < 0.35 then
        g.setColor(0.75, 0.6, 1, 0.45 * (1 - (t - scene.time) / 0.35))
        g.rectangle("fill", 64, 72, 1152, 576)
    end
    if off and t > scene.clear then
        -- Before take-off the current shows where the wind will come from.
        local u = (t - scene.clear) / math.max(0.2, scene.stop - scene.clear)
        g.setLineWidth(6)
        for k = 0, 4 do
            local x = 1120 - 150 * k - 90 * (3 * u % 1)
            g.setColor(0.72, 0.62, 1, u * (0.7 - 0.12 * k))
            g.line(x + 34, 300, x, 360, x + 34, 420)
        end
    end
    room(a)
    if a.chart.classic then
        voice(a)
    end
    local size = math.min(1, (t - scene.time) / 0.7, (scene.stop - t) / 0.4)
    if size > 0 then
        body[scene.machine](a, scene, size, pulse)
        if not scene.special then
            cracks(a, scene, size, pulse)
            durability(a, scene, size)
        end
    end
    -- Nothing may cover a call: not the scenery and not a change of scene.
    for pass = 1, 2 do
        for _, e in ipairs(a.active) do
            if e.steps and (t < e.time) == (pass == 1) then
                if pass == 1 then
                    call(a, e, e.time == nearest[e.machine])
                else
                    land(a, e)
                end
            end
        end
    end
    minions(a, scene)
    for _, e in ipairs(a.active) do
        if e.machine and e.shots and t >= e.time then
            shots(a, e)
        end
    end
    if a.chart.classic then
        returns(a, scene)
    end
    -- Show for a moment which shot it was.
    local hit = a.struck
    if a.chart.classic and hit and t - hit.time < 0.7 then
        local u = (t - hit.time) / 0.7
        tint(pink, 1 - u)
        g.setLineWidth(3)
        g.circle("line", hit.x, hit.y, 12 + 16 * u)
        g.line(hit.x - 7, hit.y - 7, hit.x + 7, hit.y + 7)
        g.line(hit.x - 7, hit.y + 7, hit.x + 7, hit.y - 7)
    end
    local ghosts = a.faded
    if ghosts and t - ghosts.time < 0.45 then
        for _, e in ipairs(ghosts) do
            shots(a, e, 0.6 * (1 - (t - ghosts.time) / 0.45))
        end
    end
end

--- Incoming beats slide to the line. Hollow is the call, solid is the strike.
function V.rhythm(a)
    local t = a.time
    local x = 640
    g.setColor(0.5, 0.55, 0.8, 0.35)
    g.setLineWidth(2)
    g.line(x - 40, 682, x + 230, 682)
    g.setColor(1, 1, 1, 0.9)
    g.line(x, 670, x, 694)
    for _, q in ipairs(a.memory.events) do
        if q.machine and not q.support and q.warningTime < t + 2.4 and (q.arrive or q.time) > t - 0.2 then
            local call, hit = q.warningTime - t, (q.arrive or q.time) - t
            if call > -0.2 and call < 2.4 then
                tint(amber, call < 0 and 1 + call / 0.2 or 0.75)
                g.circle("line", x + math.max(0, call) * 95, 682, call < 0 and 12 or 6)
            end
            if hit < 2.4 then
                tint(pink, hit < 0 and 1 + hit / 0.2 or 1)
                g.circle("fill", x + math.max(0, hit) * 95, 682, hit < 0 and 12 or 7)
            end
        end
    end
end

function V.banner(a)
    local scene = require("music_run.orchestra").scene(a.chart.plan, a.time)
    if not scene then
        return
    end
    local info, age = Machines.info[scene.machine], a.time - scene.time
    local hint, before = info.hint, a.chart.plan.scenes[scene.index - 1]
    if scene == a.chart.plan.last and not a.broken then
        local n, need = Power.cracks(a)
        hint = n >= need and "Cracked through! It breaks on the last beat" or hint
    end
    local mark, signing = a.chart.plan.signature, false
    for _, q in ipairs(mark and a.memory.events or {}) do
        local since = (q.layers or q.shot == "sign") and a.time - q.warningTime or -1
        if since >= 0 and since < 2.4 and q.debut then
            -- The song signs its name when the pattern first appears and at the peak.
            local alpha = math.min(1, since * 4, (2.4 - since) * 2)
            signing = true
            label(14, "SONG SIGNATURE", 0, 566, { amber[1], amber[2], amber[3], alpha }, 1280)
            label(24, q.debut and mark.name or mark.name .. "  +  " .. mark.other, 0, 586, { 1, 1, 1, 0.8 * alpha }, 1280)
            break
        end
    end
    local healed = a.healed and a.time - a.healed or 9
    if healed < 1.6 then
        label(14, "CLEAN SCENE   +1", 320, 24, { mint[1], mint[2], mint[3], math.min(1, 3.2 - 2 * healed) }, 220, "left")
    end
    -- Say out loud what the Director noticed about the player.
    local note = a.notice
    if note and a.time - note.time < 1.8 then
        label(14, note.text, 850, 676, { amber[1], amber[2], amber[3], math.min(1, (note.time + 1.8 - a.time) * 2) }, 360, "right")
    end
    if age < 2.2 and not signing and (a.chart.classic or not before or before.machine ~= scene.machine) then
        local alpha = math.min(1, age * 4, (2.2 - age) * 2)
        label(36, scene.medley and "FINALE   /   " .. info.name or info.name, 0, 548, { 1, 1, 1, alpha }, 1280)
        label(19, hint, 0, 598, { mint[1], mint[2], mint[3], alpha }, 1280)
    end
end
return V
