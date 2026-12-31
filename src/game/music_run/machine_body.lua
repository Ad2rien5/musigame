local g = love.graphics
local sim = require("music_run.runtime")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Power = require("music_run.power")
local Frame = require("music_run.machine_frame")
local Coach = require("music_run.coach")
local Mind = require("music_run.mind")
local Orchestra = require("music_run.orchestra")
local Palette = require("music_run.palette")
local Phrase = require("music_run.phrase")
local Signature = require("music_run.signature")
local Themes = require("music_run.themes")
-- The bodies of the machines, their damage and the scenery of the three rests.
-- Nothing here can hurt. Danger is drawn by the machine view on top of it.
local B = {}
local pi = math.pi
local pink = { 1, 0.24, 0.48 }
local function tint(c, alpha)
    g.setColor(c[1], c[2], c[3], alpha or 1)
end

-- The dark cone behind a block. The blast cannot reach into it.
function B.shadow(b)
    local a1, a2 = b.angle - b.half, b.angle + b.half
    local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
    g.polygon(
        "fill",
        640 + b.far * c1,
        84 + b.far * s1,
        640 + 1500 * c1,
        84 + 1500 * s1,
        640 + 1500 * c2,
        84 + 1500 * s2,
        640 + b.far * c2,
        84 + b.far * s2
    )
end

--- The machine is seen playing: how fresh the last note of its pattern is, from 1
-- down to 0, and the wave that note sent.
local function note(a, scene)
    local best, wave = 0, nil
    for _, e in ipairs(a.active) do
        if e.scene == scene and (e.voice == "shape" or e.voice == "stream") and a.time >= e.time then
            local u = (e.item.thin and 0.55 or 1) * (1 - (a.time - e.time) / 0.4)
            if u > best then
                best, wave = u, e
            end
        elseif e.scene == scene and e.voice == "sung" and a.time >= e.time then
            -- It opens up with every syllable, and stays open while a note is held.
            for _, n in ipairs(e.item.notes) do
                local since = a.time - math.min(a.time, math.max(n.time, n.stop - 0.25))
                local u = a.time >= n.time and 0.8 * (1 - since / 0.3) or 0
                if u > best then
                    best, wave = u, e
                end
            end
        end
    end
    return best, wave
end

local body = {}
-- Every machine leans the way the melody pushes its shots.
local function lean(a)
    return a.chart.features.turn and sim.value(a.chart, "turn", a.time) or 0
end
-- In the second part of a scene both sides work against each other.
local function split(a, scene)
    local pick, level = a.coach and a.coach.picks[scene.index], 1
    if pick and pick.choice == "calm" then
        return false
    end
    for _, part in ipairs(scene.parts or {}) do
        level = a.time >= part.time and part.level or level
    end
    return level == 2
end
function body.turntable(a, scene, size, pulse)
    local t, ring = a.time, note(a, scene)
    local r = Machines.disc * size
    -- The whole room is the record. Its slices play the mix between strikes,
    -- and it turns the way the melody is about to lead.
    for i = 0, Machines.slices - 1 do
        local u = 2 * pi * (i + 0.5) / Machines.slices
        local h = sim.value(a.chart, i % 2 == 0 and "vocals" or "other", t)
        h = h + 0.5 * ring
        g.setColor(0.62, 0.5, 1, 0.1 + 0.16 * h)
        g.arc(
            "fill",
            640,
            360,
            (Machines.disc + 14 + 120 * h) * size,
            u - pi / 12 + 0.03,
            u + pi / 12 - 0.03,
            8
        )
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
        hot = hot or e.kind == "disc" and e.machine == "turntable" and t >= e.time
    end
    for i = 1, 5 do
        g.setColor(0.62, 0.5, 1, 0.22 + 0.3 * pulse)
        g.setLineWidth(1)
        g.circle("line", 640, 360, r * (0.45 + 0.1 * i))
    end
    tint(hot and pink or { 0.62, 0.5, 1 })
    g.setLineWidth(3 + 5 * ring)
    g.circle("line", 640, 360, r + 2 + 5 * pulse + 9 * ring)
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
    g.rotate(2.1 + 0.35 * size + 0.03 * pulse + 0.16 * lean(a) + 0.09 * ring)
    g.setColor(0.82, 0.8, 1, 0.9 * size)
    g.setLineWidth(5)
    g.line(0, 0, 88, 0, 104, 12)
    g.circle("fill", 0, 0, 10)
    g.pop()
end
function body.drumkit(a, scene, size, pulse)
    local t, hit = a.time, {}
    local ring, wave = note(a, scene)
    if wave and wave.drum then
        hit[wave.drum] = ring
    end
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
function body.equalizer(a, scene, size)
    local w, ring = 1152 / Machines.columns, note(a, scene)
    for i = 0, Machines.columns - 1 do
        local x = 64 + i * w
        local h = 46 * size * (0.15 + 0.85 * sim.value(a.chart, Machines.keys[i + 1], a.time))
        -- Every note lifts the columns, one half of them higher than the other.
        h = h + (i % 2 == 0 and 44 or 24) * ring * size
        for j = 0, math.floor(h / 8) do
            g.setColor(0.62 + 0.3 * ring, 0.5 + 0.4 * ring, 1, math.max(0.12, 0.5 - 0.05 * j))
            g.rectangle("fill", x + 10, 638 - 8 * j, w - 20, 5)
        end
        g.setColor(0.62, 0.5, 1, 0.12)
        g.line(x, 72, x, 648)
    end
end

--- The neck of a guitar. Strings ring with the song and swing when plucked.
function body.strings(a, scene, size, pulse)
    local t = a.time
    local ring, wave = note(a, scene)
    local loud = sim.value(a.chart, "other", t)
    for i, y in ipairs(Machines.strings) do
        -- Every note plucks one half of the strings.
        local mine = wave and (i + wave.item.step) % 2 == 0 and ring or 0
        local swing = 2.5 * loud + 11 * mine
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
            line[#line + 1] = y
                - 14 * lean(a) * math.sin(math.pi * u)
                + swing * math.sin(math.pi * u) * math.sin(3 * math.pi * u + 40 * t + i)
        end
        g.setColor(
            0.72 + 0.2 * mine,
            0.62 + 0.3 * mine,
            1,
            math.min(1, 0.35 + 0.3 * loud + 0.4 * mine) * size
        )
        g.setLineWidth(1 + 0.45 * i + 1.5 * mine)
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
    local t, ring = a.time, note(a, scene)
    local light = sim.value(a.chart, "vocals", t) + 0.9 * ring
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
        local b = aim[x]
            or { x, 72, 0.45 * lean(a) * (split(a, scene) and (i < 3 and -1 or i > 3 and 1 or 0) or 1), 1 }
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
        g.ellipse("fill", 18, 0, 4 + 6 * ring, 12 + 3 * pulse + 5 * ring)
        g.pop()
    end
end

--- One huge cone fills with air before it blows. Blocks rise with the warning,
-- stand for one blow and break under it.
function body.cover(a, _, size, pulse)
    local t, blow = a.time, 0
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
    local charge = following and math.max(0, 1 - (following.time - t) / 0.9) or 0
    for _, e in ipairs(a.active) do
        if e.blocks then
            local grow = math.min(1, (t - e.callTime) / 0.35)
            local solid = t >= e.time or e == following
            for _, b in ipairs(e.blocks) do
                local c, s, wide = math.cos(b.angle), math.sin(b.angle), b.far * math.tan(b.half) * grow
                if solid and t < e.time then
                    g.setColor(0.72, 0.62, 1, 0.05 + 0.13 * charge)
                    B.shadow(b)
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
    tint(
        blow > 0 and pink
            or charge > 0.05 and { 0.62 + 0.38 * charge, 0.5 + 0.24 * charge, 1 - 0.74 * charge }
            or { 0.62, 0.5, 1 }
    )
    g.setLineWidth(5)
    g.circle("line", 640, 84, r + 6)
    g.setLineWidth(2)
    for k = 1, 4 do
        g.circle("line", 640, 84, r * (0.25 + 0.17 * k) * (1 - 0.08 * charge))
    end
    g.circle("fill", 640, 84, r * (0.2 + 0.12 * blow))
end

--- The themes a scene plays. At the peak there are two machines on the stage.
local function cast(a, scene)
    local t = a.chart.plan.themes
    if scene.theme == "duet" then
        return { t.main, t.chorus }
    end
    return { t[scene.theme] }
end

--- What the body says about the mind game: how far it turns, how far it moves and how
-- much light it has left. It bends to the place it has guessed, lunges when it was right,
-- stumbles when it was fooled and hangs down while it is stunned.
function B.pose(a, x, y)
    local t, mind = a.time, a.coach and a.coach.mind
    if not mind then
        return 0, 0, 0, 1
    end
    local turn, dx, dy = 0, 0, 0
    local function to(u, v, far)
        local ex, ey = u - x, v - y
        local long = math.max(1, math.sqrt(ex * ex + ey * ey))
        dx, dy = dx + far * ex / long, dy + far * ey / long
        return ex / long
    end
    local e = mind.pending
    if e and e.guess and t < e.time then
        local u = math.max(0, math.min(1, (t - e.guess.time) / 0.35))
        u = u * u * (3 - 2 * u)
        turn = -0.3 * u * to(e.claw[3], e.claw[4], 24 * u)
    end
    local caught = a.caught and t - a.caught.time or 9
    if caught < 0.7 then
        to(a.caught.x, a.caught.y, 46 * math.sin(pi * caught / 0.7) ^ 2)
    end
    local fooled = a.misread and t - a.misread.time or 9
    if fooled < 1 then
        local u = (1 - fooled) ^ 2
        turn = turn + 0.6 * u * math.sin(15 * fooled)
        to(a.misread.x, a.misread.y, -40 * u * math.min(1, 6 * fooled))
    end
    local light = 1
    if Mind.stunned(a, t) then
        local u = math.min(1, (t - a.stun.time) / 0.3, (a.stun.stop - t) / 0.3)
        turn = turn + u * (0.42 + 0.07 * math.sin(5 * t))
        dy, light = dy + 14 * u, 1 - 0.5 * u
    end
    return turn, dx, dy, light
end

--- How the fight stands. A machine that is close to breaking trembles with every beat, and
-- a broken one hangs askew and has lost most of its light.
function B.mood(a, turn, light, damage, pulse)
    if a.broken then
        local u = math.min(1, (a.time - a.broken) / 0.8)
        return turn + 0.3 * u + 0.03 * u * math.sin(2 * a.time), light * (1 - 0.45 * u), 0
    elseif damage >= 2 / 3 then
        local wild = 0.35 + 0.65 * pulse
        return turn + 0.02 * wild * math.sin(47 * a.time), light, 2.5 * wild * math.sin(61 * a.time)
    end
    return turn, light, 0
end

--- The whole face has to be seen. Only the drawing moves, the shots keep their source.
function B.inside(x, y)
    return math.max(142, math.min(1138, x)), math.max(134, math.min(586, y))
end

-- In the middle of the room it stays where its shots start and only turns.
local function place(a, theme)
    local x, y =
        Themes.at(theme, Phrase.tune(a.chart, Orchestra.scene(a.chart.plan, a.time), a.time, sim.value))
    local turn, dx, dy, light = B.pose(a, x, y)
    if theme.from == "center" then
        dx, dy = 0, 0
    end
    x, y = B.inside(x + dx, y + dy)
    return x, y, turn, light
end
local function stand(a, scene)
    return place(a, cast(a, scene)[1])
end

--- How hard the player has just hit it, from 1 down to 0.
local function struck(a)
    local t, b = a.time, a.blow
    local drop = a.blast and t - a.blast.time or 9
    local since = math.min(drop, b and t >= b.land and t - b.land or 9)
    return since < 0.6 and (1 - since / 0.6) ^ 2 or 0
end

--- The edge from which a theme fires shows the melody as a line of light.
local walls = { top = { 72, 1, 0 }, bottom = { 648, -1, 0 }, left = { 64, 1, 1 }, right = { 1216, -1, 1 } }
local function rail(mark, name, theme, slide, color, size, ring)
    local w = walls[name]
    local long = w[3] == 0 and 1152 or 576
    local line = {}
    for i = 0, 72 do
        local u = i / 72
        local high = 8 + (20 + 16 * ring) * Signature.outline(mark, u * theme.waves * 2 - slide / 576)
        local p, q = u * long, w[1] + w[2] * high
        line[2 * i + 1] = w[3] == 0 and 64 + p or q
        line[2 * i + 2] = w[3] == 0 and q or 648 - p
        g.setColor(color[1], color[2], color[3], (0.2 + 0.4 * ring) * size)
        g.setLineWidth(5)
        g.line(line[2 * i + 1], line[2 * i + 2], w[3] == 0 and 64 + p or w[1], w[3] == 0 and w[1] or 648 - p)
    end
    tint(color, size)
    g.setLineWidth(2 + 2 * ring)
    g.line(line)
end

-- Which way a machine at a place looks: into the room.
local facing = { top = pi / 2, rover = pi / 2, ends = pi / 2, bottom = -pi / 2, right = pi, corners = pi / 4 }
local across = { sides = pi, ends = -pi / 2, corners = 3 * pi / 4 }

--- The machine of this song, built from its mix and its melody.
function body.own(a, scene, size, pulse)
    local c = a.chart
    local ring, wave = note(a, scene)
    local colors, slide = Palette.of(c.plan), sim.value(c, "lead", a.time)
    local n, need = Power.cracks(a)
    local armour = Frame.armour(a, n, need)
    local blow = struck(a)
    for i, theme in ipairs(cast(a, scene)) do
        local chorus = i == 2 or scene.theme == "chorus" or scene.theme == "duet"
        local color, other = colors.line, colors.beam
        if chorus and scene.theme ~= "duet" or i == 2 then
            color, other = other, color
        end
        local sides = theme.from == "sides" and { "left", "right" }
            or theme.from == "ends" and { "top", "bottom" }
            or walls[theme.from] and { theme.from }
            or {}
        for _, name in ipairs(sides) do
            rail(c.plan.signature, name, theme, slide, color, size, ring)
        end
        local x, y, turn, light = place(a, theme)
        local shake
        turn, light, shake = B.mood(a, turn, light, n / need, pulse)
        local s = {
            x = x + shake,
            y = y,
            angle = facing[theme.from] or 0,
            lean = 0.16 * lean(a) + turn,
            blow = blow,
            mark = c.plan.signature,
            color = { color[1] * light, color[2] * light, color[3] * light },
            other = other,
            size = math.max(0.01, size),
            -- In the middle it is as small as the part of it that hurts.
            scale = theme.from == "center" and 0.8 or chorus and 1.25 or 1.1,
            open = chorus and 1 or 0.35,
            ring = ring,
            step = wave and wave.item.step or 0,
            pulse = pulse,
            bass = sim.value(c, "bass", a.time),
            voice = sim.value(c, "vocals", a.time),
            turn = slide / 90,
            time = a.time,
            left = armour.left,
            lost = armour.lost,
        }
        Frame.draw(s)
        s.x, s.y = Themes.twin(theme)
        if s.x then
            s.x, s.y = B.inside(s.x, s.y)
            s.angle = across[theme.from]
            Frame.draw(s)
        end
    end
end

--- Darkness with one light. The light is the only thing that shows the stage.
function body.spot(a, _, size)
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
    -- A tunnel of light in the colors of the song. It grows brighter to the end.
    local colors, ring = Palette.of(a.chart.plan), note(a, scene)
    local u = math.max(0, math.min(1, (a.time - scene.time) / (scene.stop - scene.time)))
    g.stencil(function()
        g.rectangle("fill", 64, 72, 1152, 576)
    end, "replace", 1)
    g.setStencilTest("equal", 1)
    for i = 0, 5 do
        local x = 1500 - (far + 288 * i) % 1728
        local c = (math.floor((far + 288 * i) / 1728) + i) % 2 == 0 and colors.line or colors.beam
        local points = { x, 72, x + 110, 72, x + 230, 360, x + 110, 648, x, 648, x + 120, 360 }
        g.setColor(c[1], c[2], c[3], (0.07 + 0.09 * u + 0.1 * pulse + 0.06 * ring) * size)
        -- Two halves, because a bent band is not a convex shape.
        g.polygon("fill", x, 72, x + 110, 72, x + 230, 360, x + 120, 360)
        g.polygon("fill", x + 120, 360, x + 230, 360, x + 110, 648, x, 648)
        g.setColor(c[1], c[2], c[3], (0.25 + 0.25 * u + 0.25 * pulse) * size)
        g.setLineWidth(2 + 2 * ring)
        g.polygon("line", points)
    end
    g.setStencilTest()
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

-- Where cracks spread from, and how far they reach.
local hearts = {
    turntable = { 640, 360, 88 },
    equalizer = { 640, 640, 150 },
    strings = { 100, 360, 150 },
    lasers = { 640, 84, 130 },
}
function B.heart(a, scene)
    if scene.theme then
        local x, y = stand(a, scene)
        return { x, y, 70 }
    end
    if scene.machine == "drumkit" then
        local d = Machines.drums.kick
        return { d[1], d[2], 1.35 * d[3] }
    end
    return hearts[scene.machine] or { 640, 84, 110 }
end

--- A thin ring on the machine empties as it takes damage.
local function durability(a, scene, size)
    local n, need = Power.cracks(a)
    local h = B.heart(a, scene)
    local r = scene.machine == "turntable" and Machines.disc + 14
        or scene.machine == "drumkit" and h[3] / 1.35 + 12
        or 46
    -- Machines on the edge only have half a ring inside the room.
    local from, span = -pi / 2, 2 * pi
    if scene.machine == "lasers" then
        from, span = 0, pi
    elseif scene.machine == "equalizer" then
        from, span = pi, pi
    end
    local left, y = math.max(0, 1 - n / need), math.min(636, h[2])
    g.setLineWidth(3)
    g.setColor(0.5, 0.45, 0.8, 0.25 * size)
    g.arc("line", "open", h[1], y, r, from, from + span, 48)
    g.setColor(0.86, 0.8, 1, 0.8 * size)
    if left > 0 then
        g.arc("line", "open", h[1], y, r, from, from + span * left, 48)
    end
end

--- The machine cracks at one third, two thirds and when it is beaten.
local function cracks(a, scene, size, pulse)
    local n, need = Power.cracks(a)
    local stage = math.floor(3 * math.min(n, need) / need)
    if stage < 1 then
        return
    end
    local h, full = B.heart(a, scene), n >= need
    local new = a.cracked and math.max(0, 1 - (a.time - a.cracked) / 0.6) or 0
    local count = 3 * stage
    -- Wide machines crack in several places along their body.
    local spots = scene.machine == "equalizer" and { 640, 208, 1072, 424, 856 }
        or scene.machine == "lasers" and Machines.lamps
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

-- Where the eye of a machine sits.
local eyes = {
    turntable = { 640, 360 },
    equalizer = { 640, 104 },
    strings = { 118, 360 },
    lasers = { 640, 108 },
}
-- How far the lid opens, the width, and the color. Mint is relief, amber warns.
local looks = {
    plain = { 0.62, 1, { 0.86, 0.8, 1 } },
    calm = { 0.32, 1.1, { 0.3, 1, 0.84 } },
    grow = { 1, 1.4, { 1, 0.95, 0.5 } },
    read = { 0.42, 1.4, { 1, 0.74, 0.26 } },
    lost = { 0.75, 1.25, { 0.3, 1, 0.84 } },
}
function B.eye(a, scene)
    if scene.theme then
        local x, y = stand(a, scene)
        return { x, y }
    end
    return eyes[scene.machine] or Machines.drums.kick
end

--- The AI has a face. It follows the player, and it changes when it decides.
local function eye(a, scene, size)
    if not a.coach or not Coach.turn(scene) then
        return
    end
    local pick, at = a.coach.picks[scene.index], B.eye(a, scene)
    local guess, lost = a.coach.mind.pending, Mind.stunned(a, a.time)
    local now, old =
        looks[lost and "lost" or guess and "read" or pick and pick.choice or "plain"], looks.plain
    local since = pick and a.time - pick.time or 9
    local u = not guess and not lost and pick and math.min(1, since / 0.25) or 1
    local open, wide = old[1] + (now[1] - old[1]) * u, (old[2] + (now[2] - old[2]) * u) * 34 * size
    local tall = 0.62 * wide * open
    local color = now[3]
    if pick and pick.choice ~= "plain" and since < 0.6 then
        tint(color, 0.9 * (1 - since / 0.6))
        g.setLineWidth(5)
        g.circle("line", at[1], at[2], wide + 190 * math.sqrt(since / 0.6))
    end
    local lid = {}
    for i = 0, 23 do
        local v = 2 * pi * i / 24
        local x = math.cos(v)
        lid[#lid + 1] = at[1] + wide * x
        lid[#lid + 1] = at[2] + tall * (math.sin(v) >= 0 and 1 or -1) * (1 - x * x)
    end
    g.setColor(0.03, 0, 0.08, 0.95 * size)
    g.setLineWidth(9)
    g.polygon("line", lid)
    g.ellipse("fill", at[1], at[2], 0.95 * wide, 0.8 * tall)
    tint(color, size)
    g.setLineWidth(3)
    g.polygon("line", lid)
    local r = 0.62 * tall
    if lost then
        -- Fooled three times: the pupil runs in circles.
        local v = 9 * a.time
        g.circle("line", at[1] + 0.3 * wide * math.cos(v), at[2] + 0.3 * tall * math.sin(v), 0.6 * r)
        return
    end
    -- The pupil looks at the player, or at the place where it expects them. Then it
    -- narrows to a slit.
    local to = guess and { guess.claw[3], guess.claw[4] } or { a.player.x, a.player.y }
    local dx, dy = to[1] - at[1], to[2] - at[2]
    local far = math.max(1, math.sqrt(dx * dx + dy * dy))
    local x, y = at[1] + 0.42 * wide * dx / far, at[2] + 0.3 * tall * dy / far
    if guess then
        g.ellipse("fill", x, y, 0.35 * r, 0.95 * r)
    else
        g.circle("fill", x, y, r)
    end
end

function B.draw(a, scene, size, pulse)
    body[scene.machine](a, scene, size, pulse)
    if not scene.special then
        cracks(a, scene, size, pulse)
        if not scene.theme then
            durability(a, scene, size)
        end
        eye(a, scene, size)
    end
end

return B
