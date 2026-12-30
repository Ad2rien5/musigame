local g = love.graphics
local sim = require("music_run.runtime")
local Machines = require("music_run.machines")
local Themes = require("music_run.themes")
local Route = require("music_run.route")
local Power = require("music_run.power")
local Body = require("music_run.machine_body")
local Orchestra = require("music_run.orchestra")
local Coach = require("music_run.coach")
local Dance = require("music_run.dance")
local Palette = require("music_run.palette")
local Signature = require("music_run.signature")
local balance = require("music_run.balance")
local leads = require("music_run.show").leads
local label = require("front.menu").label
-- Pink hurts, amber warns, mint is safe. Nothing else may use those colors.
local V = {}
local pi = math.pi
local pink, amber, mint = { 1, 0.24, 0.48 }, { 1, 0.74, 0.26 }, { 0.3, 1, 0.84 }
local sprites
local function tint(c, alpha)
    g.setColor(c[1], c[2], c[3], alpha or 1)
end
-- What a shot looks like tells which instrument sent it. The head is what hurts: pink
-- around a white core, about as wide as it hits. The tail is only light in the color
-- of the song. All of them fly along +x.
local heads = {
    -- A note without an instrument, and the signature of the song.
    orb = function(grow)
        g.circle("fill", 0, 0, 8 + grow)
    end,
    -- A heavy ball with a drum head.
    drums = function(grow)
        g.circle("fill", 0, 0, 8.5 + grow)
        for k = 0, 5 do
            local u = math.pi * (k + 0.5) / 3
            g.circle("fill", 9.5 * math.cos(u), 9.5 * math.sin(u), 2.6 + grow)
        end
        if grow == 0 then
            g.setColor(0.3, 0, 0.16)
            g.setLineWidth(1.6)
            g.circle("line", 0, 0, 6.4)
        end
    end,
    -- A blunt front, like pressed air.
    bass = function(grow)
        g.rectangle("fill", -6.5 - grow, -10.5 - grow, 13 + 2 * grow, 21 + 2 * grow, 6)
    end,
    -- A drop that is drawn out like a held note.
    vocals = function(grow)
        g.circle("fill", 0, 0, 7.5 + grow)
        g.polygon("fill", -14 - 2 * grow, 0, -1, -7.4 - grow, -1, 7.4 + grow)
    end,
    -- A cut gem for keys and strings.
    other = function(grow)
        local r = 1.4 * grow
        g.polygon("fill", 11 + r, 0, 0, 8.5 + r, -11 - r, 0, 0, -8.5 - r)
    end,
}
local tails = {
    orb = function() end,
    drums = function()
        g.setLineWidth(2)
        for k = 1, 3 do
            g.setColor(1, 1, 1, 0.95 - 0.25 * k)
            g.circle("line", -13 * k, 0, 8 - 1.8 * k)
        end
    end,
    bass = function()
        for k = 1, 3 do
            g.setColor(1, 1, 1, 1 - 0.25 * k)
            g.setLineWidth(3.6 - 0.8 * k)
            g.arc("line", "open", -10 * k, 0, 12, -0.9, 0.9, 12)
        end
    end,
    vocals = function()
        for k = 0, 15 do
            g.setColor(1, 1, 1, 0.8 * (1 - k / 16))
            local x, w, n = -8 - 2.5 * k, 5 * (1 - k / 16), 5 * (1 - (k + 1) / 16)
            g.polygon("fill", x, -w, x, w, x - 2.5, n, x - 2.5, -n)
        end
    end,
    other = function()
        g.setLineWidth(2)
        for k = 0, 2 do
            g.setColor(1, 1, 1, 0.9 - 0.25 * k)
            g.line(-13 - 11 * k, 0, -20 - 11 * k, 0)
        end
        g.setColor(1, 1, 1, 0.6)
        g.line(-6, -6, -22, 0)
        g.line(-6, 6, -22, 0)
    end,
}
-- All of them share one picture, so a full room is drawn in two strokes.
local names, wide, tall, zoom = { "orb", "drums", "bass", "vocals", "other" }, 240, 96, 3
local function load()
    sprites = { image = g.newCanvas(2 * wide, #names * tall, { dpiscale = 1 }), head = {}, tail = {} }
    g.push("all")
    g.reset()
    g.setCanvas(sprites.image)
    for i, name in ipairs(names) do
        for k, part in ipairs({ "head", "tail" }) do
            sprites[part][name] =
                g.newQuad((k - 1) * wide, (i - 1) * tall, wide, tall, 2 * wide, #names * tall)
            g.push()
            g.translate((k - 1) * wide + 180, (i - 0.5) * tall)
            g.scale(zoom)
            if k == 2 then
                tails[name]()
            else
                g.setColor(0.13, 0, 0.09, 0.85)
                heads[name](2.4)
                tint(pink)
                heads[name](0)
                g.setColor(1, 0.97, 0.97)
                g.circle("fill", 0, 0, 3.8)
            end
            g.pop()
        end
    end
    g.pop()
end

--- Paint every sprite once. Loading screens call this before the run.
function V.warm()
    if not sprites then
        load()
    end
end

--- The instrument a wave plays. At the peak both themes keep their own.
local function player(e)
    if e.voice == "sign" then
        return "orb"
    end
    local scene, voice = e.scene, e.item and e.item.voice
    local key = scene
        and (
            scene.theme == "duet" and voice and voice.lead
            or scene.lead
            or voice and voice.lead
            or leads[scene.machine]
        )
    return heads[key] and key or "orb"
end

--- Draw the heads or the tails of one wave.
local function shots(a, e, part, faint)
    local tail = part == "tail"
    if tail and a.frozen then
        return
    end
    local now = faint and e.stop - 0.001 or e.held or a.time
    local rays, clock = sim.shape(a.chart, e, now, true), sim.value(a.chart, "flowClock", now)
    local quad = sprites[part][player(e)]
    local birth = 1 + 0.5 * math.max(0, 1 - (now - e.time) / 0.16)
    local scale = birth * (1 + 0.14 * sim.value(a.chart, "pulse", a.time)) / zoom
    local alpha, r, b, c = faint or e.held and 0.35 or 1, 1, 1, 1
    local long = 1
    if tail then
        -- Shots jump with the notes, and the tail shows how fast they are right now.
        local rate = (clock - sim.value(a.chart, "flowClock", now - 0.03)) / 0.03
        long = math.max(0.6, math.min(1.7, 0.55 + 0.65 * rate))
        local k = Palette.of(a.chart.plan)[e.scene and e.scene.theme == "chorus" and "line" or "beam"]
        r, b, c = k[1], k[2], k[3]
        alpha = alpha * (0.95 - 0.4 * (a.crowd and a.crowd.level or 0))
    elseif a.frozen then
        -- No music, no motion and no harm.
        r, b, c, alpha = 0.45, 0.7, 1, 0.7
    end
    g.setColor(r * alpha, b * alpha, c * alpha, alpha)
    for _, s in ipairs(rays.shots) do
        if clock < s.out and clock >= (s.from or 0) then
            local x, y = s.x + s.dx * rays.distance, s.y + s.dy * rays.distance
            -- A bend shows itself with a short swell, and the tail grows again behind it.
            local fresh = math.max(0, 1 - (clock - (s.from or e.origin)) / 0.15)
            local size = s.bent and scale * (1 + 0.5 * fresh) or scale
            local sx = tail and scale * long * (1 - fresh) or size
            g.draw(
                sprites.image,
                quad,
                x,
                y,
                math.atan2(s.dy, s.dx),
                sx,
                tail and scale or size,
                180,
                tall / 2
            )
        end
    end
end

--- A wave glows at its source just before it leaves.
local function gather(a, e)
    local w = 1 - (e.time - a.time) / ((e.turned or e.voice == "sign") and 0.8 or 0.3)
    if w <= 0 then
        return
    end
    tint(amber, 0.7 * w)
    for _, b in ipairs(e.shots) do
        if not b.bent then
            g.circle("fill", b.px or b.x, b.py or b.y, (e.turned and 4 or 2) + (e.turned and 9 or 5) * w)
        end
    end
end

-- Slices of the record and drum sticks. Both fill the room like the columns do.
local function slab(h, mode)
    for _, w in ipairs(h.wedges or {}) do
        local half = pi / Machines.slices
        g.arc(mode, 640, 360, w[2], w[1] - half, w[1] + half, 10)
    end
    for _, b in ipairs(h.arcs or {}) do
        local r1, r2 = b[3], b[4]
        if mode == "fill" then
            g.setLineWidth(math.max(1, r2 - r1))
            g.arc("line", "open", b[1], b[2], (r1 + r2) / 2, b[5], b[6], 48)
        else
            g.arc("line", "open", b[1], b[2], r1, b[5], b[6], 48)
            g.arc("line", "open", b[1], b[2], r2, b[5], b[6], 48)
        end
    end
    for _, b in ipairs(h.beams or {}) do
        local x, y, k = b[1] + b[3] * 1500, b[2] + b[4] * 1500, math.max(0.5, h.thick or 0)
        local ox, oy = b[4] * k, -b[3] * k
        g.polygon(mode, b[1] + ox, b[2] + oy, x + ox, y + oy, x - ox, y - oy, b[1] - ox, b[2] - oy)
    end
    for _, l in ipairs(h.lines or {}) do
        local x, y, k = l[4] * 1500, -l[3] * 1500, h.thick or 0
        local ox, oy = l[3] * k, l[4] * k
        g.polygon(
            mode,
            l[1] - x + ox,
            l[2] - y + oy,
            l[1] + x + ox,
            l[2] + y + oy,
            l[1] + x - ox,
            l[2] + y - oy,
            l[1] - x - ox,
            l[2] - y - oy
        )
    end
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
        slab(h, "fill")
        h.wedges, h.arcs = e.wedges, e.arcs
        h.thick = e.thick
        tint(amber, 0.1 * alpha)
        slab(h, "fill")
        tint(amber, (0.45 + 0.5 * u) * alpha)
        g.setLineWidth(2 + 2 * u)
        slab(h, "line")
        return
    end
    for _, r in ipairs(e.rects) do
        local w, h = r[3] - r[1], r[4] - r[2]
        tint(amber, 0.1 * alpha)
        g.rectangle("fill", r[1], r[2], w, h)
        tint(amber, (0.16 + 0.2 * u) * alpha)
        g.rectangle("fill", r[1], e.hang and r[2] or r[4] - h * u, w, h * u)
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
        slab(shape, "fill")
        g.setColor(1, 0.9, 0.94)
        g.setLineWidth(3)
        slab(shape, "line")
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
        g.rectangle("fill", r[1], e.hang and r[4] - 6 or r[2], w, 6)
    end
end

-- A round bar from one place to another.
local function bar(mode, d, r, to)
    local x, y = d[1] + (d[3] - d[1]) * to, d[2] + (d[4] - d[2]) * to
    local u = (math.atan2 or math.atan)(d[4] - d[2], d[3] - d[1])
    local list = {}
    for i = 0, 24 do
        local v = u + pi / 2 + pi * i / 24
        list[#list + 1] = d[1] + r * math.cos(v)
        list[#list + 1] = d[2] + r * math.sin(v)
    end
    for i = 0, 24 do
        local v = u - pi / 2 + pi * i / 24
        list[#list + 1] = x + r * math.cos(v)
        list[#list + 1] = y + r * math.sin(v)
    end
    g.polygon(mode, list)
end

--- The machine bets on a way. First it only looks there. Then its claw appears over
-- the place of the player and that way, never moves, and closes on the drum.
local function trap(a, e)
    local d = e.claw
    local r = d[5]
    if a.time >= e.time then
        local u = math.min(1, (a.time - e.time) / math.max(0.01, e.stop - e.time))
        tint(pink, 0.95 - 0.35 * u)
        bar("fill", d, r, 1)
        g.setColor(1, 0.92, 0.95)
        g.setLineWidth(5)
        bar("line", d, r, 1)
        return
    end
    local from = Body.eye(a, e.scene)
    if a.time < e.ring then
        -- A look, not a wall: short dashes run from the eye to the place.
        local w = math.min(1, (a.time - e.warningTime) / 0.2)
        local dx, dy = d[3] - from[1], d[4] - from[2]
        local far = math.max(1, math.sqrt(dx * dx + dy * dy))
        dx, dy = dx / far, dy / far
        g.setLineWidth(2)
        for k = 0, math.floor(far / 34) do
            local at = 34 * ((k + 2 * a.time) % (far / 34))
            tint(amber, 0.5 * w * at / far)
            g.line(from[1] + dx * at, from[2] + dy * at, from[1] + dx * (at + 11), from[2] + dy * (at + 11))
        end
        tint(amber, 0.8 * w)
        g.setLineWidth(2)
        g.circle("line", d[3], d[4], 10)
        g.circle("fill", d[3], d[4], 4)
        return
    end
    -- The whole outline is there at once. The filling reaches the end on the drum.
    local u = 1 - math.max(0, math.min(1, (e.time - a.time) / (e.time - e.ring)))
    tint(amber, 0.16)
    bar("fill", d, r, 1)
    tint(amber, 0.3)
    bar("fill", d, r * u, u)
    tint(amber, 0.6 + 0.4 * u)
    g.setLineWidth(3 + 2 * u)
    bar("line", d, r, 1)
end

-- The next strike glows steadily. Later ones only blink at their call.
local function announce(a, e, nearest)
    local t = a.time
    local blink = math.max(0, 1 - (t - e.callTime) / 0.28)
    local u = nearest and 1 - math.min(1, (e.time - t) / 0.9) or 0
    if blink <= 0 and not nearest then
        return
    end
    if e.disc then
        tint(amber, 0.4 + 0.5 * u)
        g.setLineWidth(3)
        g.circle("line", e.disc[1], e.disc[2], e.disc[3] + 6)
    elseif e.spot then
        -- The rim of the light gathers before the flash.
        if nearest then
            local x, y = Route.at(e.route, t)
            tint(amber, 0.5 + 0.5 * u)
            g.setLineWidth(3 + 5 * u)
            g.circle("line", x, y, e.spot + 60 * (1 - u))
        end
    elseif e.gate then
        -- The gate opens in the right wall before it takes off.
        tint(amber, 0.25 + 0.7 * u)
        for _, r in ipairs(e.rects) do
            g.rectangle("fill", 1206 - 14 * u, r[2], 10, r[4] - r[2])
        end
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
                Body.shadow(b)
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
    -- The wall trails light behind it and burns at the edge of its gate.
    for i, r in ipairs(h.rects) do
        for k = 1, r[4] - r[2] > 4 and 5 or 0 do
            tint(pink, 0.13 - 0.02 * k)
            g.rectangle("fill", r[3] + 16 * (k - 1), r[2], 16, r[4] - r[2])
        end
        if r[4] - r[2] > 4 then
            -- A neon frame with bars of light. The frame is exactly what hurts.
            tint(pink, 0.55)
            g.rectangle("fill", r[1], r[2], r[3] - r[1], r[4] - r[2])
            g.setColor(1, 0.75, 0.85, 0.55)
            for y = r[2] + 8, r[4] - 10, 18 do
                g.rectangle("fill", r[1] + 10, y, r[3] - r[1] - 20, 8)
            end
            g.setColor(1, 0.92, 0.95)
            g.setLineWidth(4)
            g.rectangle("line", r[1] + 2, r[2] + 2, r[3] - r[1] - 4, r[4] - r[2] - 4)
            g.rectangle("fill", r[1] - 5, i == 1 and r[4] - 6 or r[2], r[3] - r[1] + 10, 6)
        end
    end
end

--- A machine that took enough damage falls apart.
local function wreck(a)
    local t = a.broken and a.time - a.broken or 9
    if t < 2.2 then
        local h, u = Body.heart(a, a.chart.plan.last), t / 2.2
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
    local scene = Orchestra.scene(a.chart.plan, b.time)
    local h, k = Body.heart(a, scene), b.power / 100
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
            g.line(
                b.x + (h[1] - b.x) * from,
                b.y + (h[2] - b.y) * from,
                b.x + (h[1] - b.x) * to,
                b.y + (h[2] - b.y) * to
            )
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
        label(
            24,
            string.format("POWER  %d%%", b.power),
            440,
            300,
            { mint[1], mint[2], mint[3], math.min(1, 2.6 - 2 * t) },
            400
        )
    end
end

--- The blow of a full gauge: the melody of the song, folded into a star, flies to the
-- machine and takes the shots nearby along. It hits on the beat.
local function counter(a)
    local b = a.blow
    local since = b and a.time - b.time or 9
    if since > 2.2 or since < 0 then
        return
    end
    local long = b.land - b.time
    local h = Body.heart(a, b.scene)
    local function at(x, y, u)
        return x + (h[1] - x) * u, y + (h[2] - y) * u
    end
    if since < 0.45 then
        local u = since / 0.45
        tint(mint, 0.9 * (1 - u))
        g.setLineWidth(6 * (1 - u) + 1)
        g.circle("line", b.x, b.y, 30 + (balance.duel.clear - 30) * math.sqrt(u))
    end
    if since < long then
        local u = since / long
        local x, y = at(b.x, b.y, u * u)
        for i = 1, 10 do
            local v = math.max(0, u - 0.035 * i)
            local p, q = at(b.x, b.y, v * v)
            tint(mint, 0.4 * (1 - i / 11))
            g.circle("fill", p, q, 15 * (1 - i / 11))
        end
        for i, s in ipairs(b.shots) do
            local w = math.max(0, math.min(1, (u - 0.012 * (i % 9)) / 0.9)) ^ 2
            local p, q = at(s.x, s.y, w)
            tint(mint, 0.9)
            g.circle("fill", p, q, 6)
        end
        local mark, line = a.chart.plan.signature, {}
        for i = 0, 47 do
            local v = i / 48
            local far = 24 * (0.7 + 0.6 * Signature.outline(mark, v * mark.arms))
            line[2 * i + 1] = x + far * math.cos(2 * pi * v + 9 * since)
            line[2 * i + 2] = y + far * math.sin(2 * pi * v + 9 * since)
        end
        g.setColor(1, 1, 1)
        g.circle("fill", x, y, 13)
        tint(mint)
        g.setLineWidth(4)
        g.polygon("line", line)
        return
    end
    local u = (since - long) / 0.6
    if u < 1 then
        for i = 0, 1 do
            tint(i == 0 and mint or { 1, 1, 1 }, (1 - u) ^ 1.5)
            g.setLineWidth(9 * (1 - u) + 1)
            g.circle("line", h[1], h[2], 30 + (190 - 60 * i) * math.sqrt(u))
        end
        for i = 1, 14 do
            local v = 2 * pi * i / 14 + 0.3 * (i % 3)
            local far = 60 + (120 + 50 * (i % 3)) * (1 - (1 - u) ^ 2)
            local c, s = math.cos(v), math.sin(v)
            tint(mint, 1 - u)
            g.setLineWidth(3)
            g.line(
                h[1] + far * c,
                h[2] + far * s,
                h[1] + (far + 26 * (1 - u)) * c,
                h[2] + (far + 26 * (1 - u)) * s
            )
        end
    end
end

--- The current of the song: faint dashes drift the way the melody pushes.
local function current(a, scene)
    local c, t = a.chart, a.time
    local turn = c.features.turn and sim.value(c, "turn", t)
    local k = Palette.of(c.plan).beam
    local drift = sim.value(c, "lead", t)
    local dim = 0.42 * (1 - 0.5 * (a.crowd and a.crowd.level or 0))
    g.setLineWidth(3)
    for i = 0, 27 do
        local x, y = 120 + (i * 353) % 1040, 120 + (i * i * 37 + i * 131) % 480
        local dx, dy, force = Dance.current(c, scene, x, y, turn)
        if force == 0 then
            return
        end
        -- They move with the pattern, but faster, so the way is easy to see.
        local side = turn < 0 and -1 or 1
        local far = (3 * side * drift + 57 * i) % 160 - 80
        local fade = 1 - math.abs(far) / 80
        x, y = x + dx * far, y + dy * far
        g.setColor(k[1], k[2], k[3], dim * force * fade)
        g.line(x - 16 * dx, y - 16 * dy, x + 16 * dx, y + 16 * dy)
        g.line(x + 6 * dx - 8 * dy, y + 6 * dy + 8 * dx, x + 16 * dx, y + 16 * dy)
        g.line(x + 6 * dx + 8 * dy, y + 6 * dy - 8 * dx, x + 16 * dx, y + 16 * dy)
    end
end

--- A step in time leaves a short trail of arrows behind the ship, longer in a long dance.
local function dance(a)
    local d, p = a.dance, a.player
    local fresh = d and d.at and 1 - (a.time - d.at) / 0.4 or 0
    if fresh <= 0 or not d.dx then
        return
    end
    local k = Palette.of(a.chart.plan).beam
    local dx, dy = d.dx, d.dy
    g.setLineWidth(3)
    for i = 1, math.min(4, 1 + math.floor(d.row / 3)) do
        local x, y = p.x - dx * (40 + 15 * i), p.y - dy * (40 + 15 * i)
        g.setColor(k[1], k[2], k[3], fresh * (1 - 0.18 * i))
        g.line(
            x - 6 * dx - 9 * dy,
            y - 6 * dy + 9 * dx,
            x + 5 * dx,
            y + 5 * dy,
            x - 6 * dx + 9 * dy,
            y - 6 * dy - 9 * dx
        )
    end
end

--- Everything the player did to the machine, and the shield that took a hit.
function V.power(a)
    wreck(a)
    blast(a)
    counter(a)
    dance(a)
    local caught = a.caught
    if caught and a.time - caught.time < 1.1 then
        local u = (a.time - caught.time) / 1.1
        local color = { amber[1], amber[2], amber[3], math.min(1, 2 - 2 * u) }
        label(24, "READ YOU", caught.x - 100, caught.y - 80 - 18 * u, color, 200)
        label(16, "It knew you go " .. caught.move, caught.x - 160, caught.y - 50 - 18 * u, color, 320)
    end
    local fooled = a.misread
    if fooled and a.time - fooled.time < 0.9 then
        local u = (a.time - fooled.time) / 0.9
        local color = { mint[1], mint[2], mint[3], math.min(1, 2 - 2 * u) }
        tint(mint, 0.8 * (1 - u))
        g.setLineWidth(3)
        g.circle("line", fooled.x, fooled.y, 26 + 60 * u)
        label(24, "MISREAD", fooled.x - 100, fooled.y - 66 - 18 * u, color, 200)
        if fooled.row >= 3 then
            label(16, "It lost you. One bar of rest", fooled.x - 160, fooled.y - 36 - 18 * u, color, 320)
        end
    end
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

--- The great moment: the room goes dark and the melody of the song opens as a seal in its
-- middle. Every figure it sends leaves an echo of its outline.
local function seal(a)
    local m, t = a.chart.plan.moment, a.time
    if not m or t < m.from - 1.1 or t > m.to + 0.4 then
        return
    end
    local open = math.min(1, (t - m.from + 1.1) / 0.9) * math.min(1, (m.to + 0.4 - t) / 0.6)
    local mark, k = a.chart.plan.signature, Palette.of(a.chart.plan)
    local fired, count = 9, 0
    for _, at in ipairs(m.times) do
        if t >= at then
            fired, count = t - at, count + 1
        end
    end
    g.setColor(0, 0, 0.02, 0.5 * open)
    g.rectangle("fill", 64, 72, 1152, 576)
    local turn = 0.4 * (t - m.from)
    local function curve(r)
        local line = {}
        for i = 0, 95 do
            local u = i / 96
            local far = r * (0.62 + 0.5 * Signature.outline(mark, u * mark.arms))
            line[2 * i + 1] = 640 + far * math.cos(2 * pi * u + turn)
            line[2 * i + 2] = 360 + far * math.sin(2 * pi * u + turn)
        end
        return line
    end
    for i = 1, 3 do
        local u = fired / 1.6 - 0.12 * (i - 1)
        if u > 0 and u < 1 then
            local c = i % 2 == 1 and k.beam or k.line
            g.setColor(c[1], c[2], c[3], 0.5 * (1 - u) * open)
            g.setLineWidth(6 * (1 - u) + 1)
            g.polygon("line", curve(80 + 420 * u))
        end
    end
    local hit = math.max(0, 1 - fired / 0.35)
    local r = (84 + 16 * hit) * open
    g.setColor(0.03 + 0.5 * hit * k.beam[1], 0.02 + 0.5 * hit * k.beam[2], 0.09 + 0.5 * hit * k.beam[3], 0.95)
    g.circle("fill", 640, 360, 0.72 * r)
    g.setColor(k.beam[1], k.beam[2], k.beam[3], open)
    g.setLineWidth(4 + 4 * hit)
    g.polygon("line", curve(r))
    g.setColor(k.line[1], k.line[2], k.line[3], 0.8 * open)
    g.setLineWidth(2)
    g.circle("line", 640, 360, math.max(1, 0.5 * r))
    -- One light per figure tells how long it lasts.
    for i = 1, #m.times do
        local u = -pi / 2 + 2 * pi * (i - 1) / #m.times
        g.setColor(1, 1, 1, (i <= count and 1 or 0.3) * open)
        g.circle("fill", 640 + 0.3 * r * math.cos(u), 360 + 0.3 * r * math.sin(u), 5)
    end
end

--- How full of shots the room is, from 0 to 1. The more there is to dodge, the darker
-- everything else gets. It follows slowly, so nothing flickers.
function V.crowd(a)
    local n = 0
    for _, e in ipairs(a.active) do
        for _, b in ipairs(e.shots and a.time >= e.time and e.shots or {}) do
            n = n + (b.bent and 0 or 1)
        end
    end
    local last = a.crowd or { level = 0, time = a.time }
    local step = math.min(0.1, math.abs(a.time - last.time)) * 1.5
    local want = math.max(0, math.min(1, (n - 40) / 90))
    a.crowd = { level = last.level + math.max(-step, math.min(step, want - last.level)), time = a.time }
    return a.crowd.level
end

function V.scene(a)
    V.warm()
    local t = a.time
    local scene = Orchestra.scene(a.chart.plan, t)
    if not scene then
        return
    end
    local pulse = sim.value(a.chart, "pulse", t)
    -- Dim the scenery while a machine is performing.
    -- The room wakes up with the song: dark and slow, then bright and fast.
    local heat = sim.value(a.chart, "heat", t)
    -- After a blow of the player it stays bright for a few bars.
    local glow = a.blast and 0.2 * math.max(0, 1 - (t - a.blast.time) / 6) or 0
    local shade = math.max(
        0.12,
        (t < scene.clear and 0.7 or 0.5) - (scene.style.name == "chorus" and 0.42 or 0.28) * heat - glow
    )
    g.setColor(0.01, 0.01, 0.04, math.min(0.82, shade + 0.25 * (a.crowd and a.crowd.level or 0)))
    g.rectangle("fill", 64, 72, 1152, 576)
    current(a, scene)
    local nearest = {}
    for _, e in ipairs(a.active) do
        if e.machine and t < e.time and not e.disc and e.kind ~= "trap" then
            nearest[e.machine] = math.min(nearest[e.machine] or math.huge, e.time)
        end
    end
    for _, e in ipairs(a.active) do
        -- Shots are drawn later, on top of the scenery.
        local mine = e.machine and not e.steps and e.kind ~= "trap"
        if e.show and not e.steps and t < e.time then
            gather(a, e)
        elseif mine and t < e.time then
            announce(a, e, e.gate or e.time == nearest[e.machine])
        elseif mine and not e.shots then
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
    g.setColor(0.72, 0.6, 1, 0.45)
    g.setLineWidth(2 + 2 * sim.value(a.chart, "bass", t))
    g.rectangle("line", 64, 72, 1152, 576, 6)
    local size = math.min(1, (t - scene.time) / 0.7, (scene.stop - t) / 0.4)
    if size > 0 then
        Body.draw(a, scene, size, pulse)
    end
    seal(a)
    for _, e in ipairs(a.active) do
        if e.kind == "trap" then
            trap(a, e)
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
    -- The tails lie under every head, so nothing ever covers what hurts.
    local ghosts = a.faded
    g.setBlendMode("alpha", "premultiplied")
    for _, part in ipairs({ "tail", "head" }) do
        for _, e in ipairs(a.active) do
            if e.machine and e.shots and t >= e.time then
                shots(a, e, part)
            end
        end
        if ghosts and t - ghosts.time < 0.45 then
            for _, e in ipairs(ghosts) do
                shots(a, e, part, 0.6 * (1 - (t - ghosts.time) / 0.45))
            end
        end
    end
    g.setBlendMode("alpha")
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
        if q.machine and q.warningTime < t + 2.4 and (q.arrive or q.time) > t - 0.2 then
            local ask, hit = q.warningTime - t, (q.arrive or q.time) - t
            if ask > -0.2 and ask < 2.4 then
                tint(amber, ask < 0 and 1 + ask / 0.2 or 0.75)
                g.circle("line", x + math.max(0, ask) * 95, 682, ask < 0 and 12 or 6)
            end
            if hit < 2.4 then
                tint(pink, hit < 0 and 1 + hit / 0.2 or 1)
                g.circle("fill", x + math.max(0, hit) * 95, 682, hit < 0 and 12 or 7)
            end
        end
    end
end

function V.banner(a)
    local scene = Orchestra.scene(a.chart.plan, a.time)
    if not scene then
        return
    end
    local info, age = Machines.info[scene.machine], a.time - scene.time
    if scene.theme then
        info = Themes.info(a.chart.plan.themes, scene.theme)
    end
    local hint, before = info.hint, a.chart.plan.scenes[scene.index - 1]
    if scene == a.chart.plan.last and not a.broken then
        local n, need = Power.cracks(a)
        hint = n >= need and "Cracked through! It breaks on the last beat" or hint
    end
    -- What the AI changes from here on, and why. Nothing else is written meanwhile.
    if scene.index == 1 then
        hint = "Fly with the arrows. Moving with them fills your ring"
    end
    local pick = a.coach and a.coach.picks[scene.index]
    local told = pick and a.time - pick.time or 9
    local title, why = nil, nil
    if told < 2.4 then
        title, why = Coach.text(pick)
    end
    if title then
        local color = pick.choice == "calm" and mint or amber
        local alpha = math.min(1, told * 8, (2.4 - told) * 2)
        label(36, title, 0, 548, { color[1], color[2], color[3], alpha }, 1280)
        label(19, why, 0, 598, { 1, 1, 1, 0.9 * alpha }, 1280)
    end
    local mark, signing = a.chart.plan.signature, false
    local moment = a.chart.plan.moment
    local into = moment and a.time - moment.from + 1.1 or -1
    if into >= 0 and into < 2.8 and not title then
        local alpha = math.min(1, into * 4, (2.8 - into) * 2)
        signing = true
        label(14, "THE HEART OF THE SONG", 0, 556, { amber[1], amber[2], amber[3], alpha }, 1280)
        label(36, mark.name, 0, 576, { 1, 1, 1, alpha }, 1280)
    end
    for _, q in ipairs(mark and not title and not signing and a.memory.events or {}) do
        local since = q.shot == "sign" and a.time - q.warningTime or -1
        if since >= 0 and since < 2.4 and q.debut then
            -- The song signs its name when the pattern first appears and at the peak.
            local alpha = math.min(1, since * 4, (2.4 - since) * 2)
            signing = true
            label(14, "SONG SIGNATURE", 0, 566, { amber[1], amber[2], amber[3], alpha }, 1280)
            label(24, mark.name, 0, 586, { 1, 1, 1, 0.8 * alpha }, 1280)
            break
        end
    end
    local healed = a.healed and a.time - a.healed or 9
    if healed < 1.6 then
        label(
            14,
            "NO HIT   +1",
            320,
            24,
            { mint[1], mint[2], mint[3], math.min(1, 3.2 - 2 * healed) },
            220,
            "left"
        )
    end
    local note = a.notice
    if note and a.time - note.time < 1.8 then
        label(
            14,
            note.text,
            850,
            676,
            { amber[1], amber[2], amber[3], math.min(1, (note.time + 1.8 - a.time) * 2) },
            360,
            "right"
        )
    end
    if
        age < 2.2
        and not signing
        and not title
        and (not before or before.machine ~= scene.machine or before.theme ~= scene.theme)
    then
        local alpha = math.min(1, age * 4, (2.2 - age) * 2)
        label(36, info.name, 0, 548, { 1, 1, 1, alpha }, 1280)
        label(19, hint, 0, 598, { mint[1], mint[2], mint[3], alpha }, 1280)
    end
end

return V
