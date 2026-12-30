local g = love.graphics
-- The build of a song's own machine. The loudest layer of the mix gives the frame, the
-- second one its limbs, the melody the length of its parts. Everything is drawn at
-- the origin and looks along +x, into the room. Nothing here can hurt.
local F = {}
local pi, sin, cos, min, max = math.pi, math.sin, math.cos, math.min, math.max
F.plates = 9
-- The plates behind the machine stay longest, so every loss is seen.
local order = { 7, 8, 6, 9, 5, 1, 4, 2, 3 }

local function outline(s, light, wide)
    local k = s.color
    g.setColor(k[1] + (1 - k[1]) * light, k[2] + (1 - k[2]) * light, k[3] + (1 - k[3]) * light, s.size)
    g.setLineWidth(wide or 3)
end
local function dark(s, light)
    local k = s.color
    g.setColor(0.03 + 0.4 * light * k[1], 0.02 + 0.4 * light * k[2], 0.08 + 0.4 * light * k[3], 0.96 * s.size)
end
--- A convex part: a dark body that lights up with a note, and a clear edge.
local function part(s, light, points)
    dark(s, light)
    g.polygon("fill", points)
    outline(s, 0.6 * light, 2.5 + 1.5 * light)
    g.polygon("line", points)
end
local function round(s, light, x, y, r)
    dark(s, light)
    g.circle("fill", x, y, r)
    outline(s, 0.6 * light, 2.5 + 1.5 * light)
    g.circle("line", x, y, r)
end
--- A loudspeaker whose cone moves with the bass.
local function cone(s, light, x, y, r)
    round(s, light, x, y, r)
    outline(s, 0.6 * light, 2)
    g.circle("line", x, y, r * (0.55 + 0.25 * s.bass + 0.12 * light))
    g.circle("fill", x, y, r * (0.2 + 0.15 * s.bass + 0.1 * light))
end

--- The middle, where the eye sits. A second body has no eye and shows a dial.
local function hub(s, r)
    round(s, 0.5 * s.ring, 0, 0, r)
    cone(s, s.ring, 0, 0, 0.5 * r)
end

local frame, limb = {}, {}
-- Drums: a kettle with a stretched head.
function frame.wheel(s)
    local r, n = 50 + 3 * s.pulse + 5 * s.ring, s.mark.arms + 3
    round(s, s.ring, 0, 0, r)
    outline(s, 0.5 * s.ring, 2)
    g.circle("line", 0, 0, 0.8 * r)
    local rope = {}
    for i = 0, 2 * n - 1 do
        local u, far = pi * i / n, i % 2 == 0 and r or 0.8 * r
        rope[2 * i + 1], rope[2 * i + 2] = far * cos(u), far * sin(u)
        if i % 2 == 0 then
            g.circle("fill", (r + 4) * cos(u), (r + 4) * sin(u), 4.5)
        end
    end
    g.polygon("line", rope)
    cone(s, s.ring, 0, 0, 22)
end
-- Bass: a cabinet with two cones. The melody is its crest.
function frame.wave(s)
    local deep, long = 40 + 2 * s.pulse, 84
    for i = 1, 16 do
        local y = -long + 2 * long * (i - 0.5) / 16
        local high = 6 + (12 + 12 * s.ring) * s.mark.contour[i]
        outline(s, 0.5 * s.ring)
        g.rectangle("fill", deep, y - 3, high, 6)
    end
    part(s, 0.6 * s.ring, { -deep, -long, deep, -long + 10, deep, long - 10, -deep, long })
    cone(s, s.ring, 0, 0, 20)
    cone(s, s.ring, 0, -53, 23)
    cone(s, s.ring, 0, 53, 23)
end
-- Voice: a flower of horns that opens when somebody sings.
function frame.flower(s)
    local n, open = s.mark.arms, 0.5 + 0.3 * s.voice + 0.2 * s.ring
    for i = 0, n - 1 do
        local u = 2 * pi * i / n + s.turn
        local mine = (s.step + i) % 2 == 0 and s.ring or 0.3 * s.ring
        local far = 54 + 16 * s.mark.contour[1 + math.floor(16 * i / n)] + 8 * mine
        local half = open * pi / n
        part(s, mine, {
            24 * cos(u - 0.12),
            24 * sin(u - 0.12),
            far * cos(u - half),
            far * sin(u - half),
            (far + 7) * cos(u),
            (far + 7) * sin(u),
            far * cos(u + half),
            far * sin(u + half),
            24 * cos(u + 0.12),
            24 * sin(u + 0.12),
        })
    end
    hub(s, 36)
end
-- Melody: an organ. Its pipes are as long as the tune is high, and take turns.
function frame.spiral(s)
    local n = 7 + s.mark.arms
    for i = 1, n do
        local u = (i - (n + 1) / 2) * 2.7 / n
        local mine = (s.step + i) % 3 == 0 and s.ring or 0
        local far = 50 + 34 * s.mark.contour[1 + math.floor(15 * (i - 1) / (n - 1))] + 8 * mine
        local c, d, k = cos(u), sin(u), 5
        part(s, mine, {
            20 * c - k * d,
            20 * d + k * c,
            far * c - k * d,
            far * d + k * c,
            far * c + k * d,
            far * d - k * c,
            20 * c + k * d,
            20 * d - k * c,
        })
    end
    hub(s, 38)
end
-- Cymbals: a tower of plates that tip over with every note.
function frame.weave(s)
    for i = 0, 2 do
        g.push()
        g.translate(-26 + 26 * i, 0)
        g.rotate(
            (s.step % 2 == 0 and 1 or -1) * (0.05 + 0.2 * s.ring) * (i - 0.4) + 0.03 * sin(7 * s.time + i)
        )
        local tall = 92 - 20 * i
        dark(s, 0.7 * s.ring)
        g.ellipse("fill", 0, 0, 10, tall, 40)
        outline(s, 0.6 * s.ring, 2.5)
        g.ellipse("line", 0, 0, 10, tall, 40)
        g.line(0, -0.8 * tall, 0, 0.8 * tall)
        g.pop()
    end
    hub(s, 36)
end

-- Limbs reach along the wall, `side` is -1 or 1 and `hit` is the note this one plays.
function limb.wheel(s, side, hit, far)
    local x, y = -10, side * (74 + 22 * far)
    local u = side * (1.25 - 0.95 * hit)
    outline(s, 0.5 * hit, 7)
    g.line(0, side * 34, x, y)
    g.circle("fill", x, y, 7)
    outline(s, 0.6 * hit, 4)
    local long = 62
    g.line(x, y, x + long * cos(u), y + long * sin(u))
    g.circle("fill", x + long * cos(u), y + long * sin(u), 7 + 3 * hit)
end
function limb.wave(s, side, hit, far)
    local y = side * (98 + 22 * far)
    outline(s, 0, 5)
    g.line(0, side * 30, 0, y)
    part(s, 0.5 * hit, { -24, y - 24, 20, y - 20, 20, y + 20, -24, y + 24 })
    cone(s, hit, -1, y, 16)
end
function limb.flower(s, side, hit, far)
    local y, w = side * (90 + 24 * far), 16 + 8 * hit
    outline(s, 0.4 * hit, 6)
    g.line(-10, side * 30, -16, y)
    part(s, hit, { -18, y - 5, 18, y - w, 26 + 8 * hit, y, 18, y + w, -18, y + 5 })
end
function limb.spiral(s, side, hit, far)
    for k = 1, 3 do
        local line = {}
        for i = 0, 12 do
            local u = i / 12
            line[2 * i + 1] = -22 + 11 * k + (5 + 12 * hit) * u * sin(5 * u - 6 * s.time + k)
            line[2 * i + 2] = side * (34 + (76 + 36 * far + 8 * k) * u)
        end
        outline(s, 0.6 * hit, 2 + hit)
        g.line(line)
        g.circle("fill", line[25], line[26], 3 + 2 * hit)
    end
end
function limb.weave(s, side, hit, far)
    local y = side * (94 + 26 * far)
    outline(s, 0, 4)
    g.line(-20, side * 30, -26, y, -4, y)
    g.push()
    g.translate(0, y)
    g.rotate(side * 0.45 * hit * cos(26 * s.time))
    dark(s, hit)
    g.ellipse("fill", 0, 0, 7, 27)
    outline(s, 0.6 * hit, 2.5)
    g.ellipse("line", 0, 0, 7, 27)
    g.pop()
end

--- Armour around the frame. It is the life of the machine: a blow tears plates off.
local function armour(s, left, lost)
    local wide = 2 * pi / F.plates
    local function plate(i, away, alpha)
        local u = -pi / 2 + wide * (order[i] - 0.5)
        g.push()
        g.translate((74 + away) * cos(u), (74 + away) * sin(u))
        g.rotate(u + away / 45)
        g.setColor(0.1, 0.08, 0.2, 0.9 * alpha)
        g.polygon("fill", -5, -19, 4, -15, 4, 15, -5, 19)
        g.setColor(0.86, 0.8, 1, alpha)
        g.setLineWidth(2)
        g.polygon("line", -5, -19, 4, -15, 4, 15, -5, 19)
        g.pop()
    end
    for i = 1, left do
        plate(i, 3 * s.pulse, s.size)
    end
    for i, at in pairs(lost) do
        local u = (s.time - at) / 0.9
        if u >= 0 and u < 1 then
            plate(i, 260 * (1 - (1 - u) ^ 2), 1 - u)
        end
    end
end

--- Draw one machine. `s` holds its place, its colors and what it hears right now.
function F.draw(s)
    g.push()
    g.translate(s.x, s.y)
    g.rotate(s.angle + s.lean)
    -- Playing a note throws it back, a blow of the player even more.
    g.translate(-7 * s.ring - 26 * s.blow, 0)
    g.scale(s.size * s.scale)
    local first = s.color
    s.color = s.other
    for side = -1, 1, 2 do
        local mine = (s.step % 2 == 0) == (side > 0)
        limb[s.mark.second](s, side, mine and s.ring or 0.15 * s.ring, s.open)
    end
    s.color = first
    if s.left then
        armour(s, s.left, s.lost)
    end
    frame[s.mark.family](s)
    g.pop()
end

--- How many plates are left, and when each of the others flew off.
function F.armour(a, n, need)
    local left = max(0, math.ceil(F.plates * (1 - min(n, need) / need) - 1e-6))
    local state = a.armour or { left = left, lost = {} }
    for i = left + 1, state.left do
        state.lost[i] = a.time
    end
    state.left = left
    a.armour = state
    return state
end
return F
