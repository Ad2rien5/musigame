local balance = require("music_run.balance")
local Route = require("music_run.route")
-- What every machine shares: its body, its shots and how they are tested.
local M = {}
local sin, cos, pi = math.sin, math.cos, math.pi
local atan = math.atan2 or math.atan
local left, right, top, bottom = 64, 1216, 72, 648
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

M.info = {
    turntable = { name = "TURNTABLE", hint = "Kicks open rings, snares spin sickles" },
    drumkit = { name = "DRUM KIT", hint = "Every drum fires its own shots" },
    equalizer = { name = "EQUALIZER", hint = "Kicks rise, snares fall" },
    strings = { name = "STRINGS", hint = "The melody picks the string" },
    lasers = { name = "LASER SHOW", hint = "Lamps open and swing with the tune" },
    cover = { name = "SPEAKER WALL", hint = "Hide in the shadow of a block" },
    spot = { name = "SPOTLIGHT", hint = "Stay in the light" },
    rush = { name = "THE DROP", hint = "Fly through the gates" },
}
--- The balance of the mix casts the machines, so a song always keeps its own.
-- Centre and spread come from 32 varied recordings and only level the scales.
function M.cast(z)
    local sum = z.drums + z.bass + z.vocals + z.other + z.hat + 1e-6
    local v, o, h = z.vocals / sum, z.other / sum, z.hat / sum
    local list = {
        { "drumkit", (z.drums / sum - 0.166) / 0.053 },
        { "equalizer", (z.bass / sum - 0.25) / 0.069 },
        { "turntable", (v + 0.5 * o - 0.387) / 0.086 },
        { "strings", (o - 0.308) / 0.089 },
        { "lasers", (0.5 * v + 3 * h - 0.247) / 0.039 },
    }
    table.sort(list, function(a, b)
        return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
    end)
    return { list[1][1], list[2][1], list[3][1] }
end
M.disc = 72
M.columns = 8
M.slices = 12
-- Six strings share the height of the room. Lamps hang under the ceiling.
M.strings = { 120, 216, 312, 408, 504, 600 }
M.light = { 185, 165, 155, 130, 118 }
M.lamps = { 160, 400, 640, 880, 1120 }
-- Sources at a wall open the whole circle as a fan: { first angle, span }.
M.fans = {
    equalizer = { 0.05 * math.pi, 0.9 * math.pi },
    lasers = { 0.05 * math.pi, 0.9 * math.pi },
    strings = { -0.45 * math.pi, 0.9 * math.pi },
}
M.keys = { "bass", "kick", "bass", "snare", "vocals", "other", "snare", "hat" }
M.drums = { kick = { 640, 150, 58 }, snare = { 390, 122, 38 }, hat = { 890, 122, 40 } }

function M.origin(name)
    if name == "turntable" then
        return 640, 360, M.disc
    elseif name == "drumkit" then
        return M.drums.kick[1], M.drums.kick[2], M.drums.kick[3]
    elseif name == "strings" then
        return 100, 360, 30
    end
    return 640, 84, 20
end

function M.event(q, kind)
    return {
        machine = q.machine,
        kind = kind,
        barrage = true,
        time = q.time,
        callTime = q.warningTime,
        impactTime = q.time,
        launchTime = q.time,
        warningTime = q.warningTime,
        phase = q.phase,
        scene = q.scene,
        item = q,
        grazed = {},
        accent = "beat",
        musicSource = "beat",
    }
end

-- Seconds along a ray until it has left the arena, on the shared flow clock.
local function exit(b)
    local s, x, y = math.huge, b.px or b.x, b.py or b.y
    if b.dx ~= 0 then
        s = math.min(s, ((b.dx > 0 and 1232 or 48) - x) / b.dx)
    end
    if b.dy ~= 0 then
        s = math.min(s, ((b.dy > 0 and 664 or 56) - y) / b.dy)
    end
    return math.max(0, s) / b.speed
end

local fans = { split = { -0.55, 0, 0.55 }, burst = { -0.9, -0.45, 0, 0.45, 0.9 } }
-- A bent path is two straight ones. The second starts on a beat and is stored
-- as a ray from the launch, so drawing, damage and planning need no new math.
function M.twist(c, e, v, q, spin)
    local kind = q.twist
    if kind == "needle" then
        local kept = {}
        for i = 1, #e.shots, 2 do
            local b = e.shots[i]
            b.kind, b.speed = "needle", math.min(balance.speed, 1.35 * b.speed)
            kept[#kept + 1] = b
        end
        e.shots = kept
    elseif q.turn and (kind == "split" or kind == "turn") then
        local origin, at = v(c, "flowClock", q.time), v(c, "flowClock", q.turn)
        local d, list = at - origin, {}
        e.turn = q.turn
        for i, b in ipairs(e.shots) do
            list[#list + 1] = b
            local x, y = b.x + b.dx * b.speed * d, b.y + b.dy * b.speed * d
            local flying = (b.from or 0) < at
            local fan = flying and kind == "turn" and { spin * 0.85 }
                or flying and i % 4 == 2 and (q.star == 5 and fans.burst or fans.split)
            if fan and x > left and x < right and y > top and y < bottom then
                b.out, b.kind = at, kind == "split" and "big" or "turner"
                for _, u in ipairs(fan) do
                    local dx, dy = b.dx * cos(u) - b.dy * sin(u), b.dy * cos(u) + b.dx * sin(u)
                    list[#list + 1] = {
                        x = x - dx * b.speed * d,
                        y = y - dy * b.speed * d,
                        dx = dx,
                        dy = dy,
                        speed = b.speed,
                        from = at,
                        px = x,
                        py = y,
                        parent = b,
                    }
                end
            end
        end
        e.shots = list
    end
end

function M.finish(c, e, v)
    local clock, far = c.features.flowClock, 0
    local origin = v(c, "flowClock", e.time)
    for _, b in ipairs(e.shots) do
        b.out = b.out or (b.from or origin) + exit(b)
        far = math.max(far, b.out)
    end
    local i = math.floor(e.time * c.fps) + 1
    while clock[i + 1] and clock[i] < far do
        i = i + 1
    end
    -- The stage is always cleared before the next machine enters.
    e.stop = math.min(i / c.fps, e.voice and e.scene.leave or e.scene.clear)
    e.motion, e.endTime, e.life = "Pulse", e.stop, e.stop - e.time
    return e
end

--- Pick the speed that brings a shot to its target exactly on a step of the
-- song. `far(t)` is the distance it has to cover by then.
function M.arrive(c, v, from, want, far)
    local origin, best, speed = v(c, "flowClock", from), math.huge, want
    for _, t in ipairs(c.plan and c.plan.steps or {}) do
        if t > from + 4.5 then
            break
        elseif t > from + 0.3 then
            local flown = v(c, "flowClock", t + 0.05) - origin
            local need = flown > 0 and far(t + 0.05) / flown or 0
            if need >= 90 and need <= balance.speed and math.abs(need - want) < best then
                best, speed = math.abs(need - want), need
            end
        end
    end
    return speed
end

function M.shoot(p, e, x, y, angle, speed)
    if (x - p.x) ^ 2 + (y - p.y) ^ 2 > 150 ^ 2 then
        e.shots[#e.shots + 1] =
            { x = x, y = y, dx = cos(angle), dy = sin(angle), speed = math.min(speed, balance.speed) }
    end
end

function M.shape(e, t, clock)
    if e.gate then
        -- A wall that flies on the song's clock and lunges with every beat.
        local d, rects = e.gate, {}
        local x = d.goal + d.speed * (d.clock - clock)
        -- Some openings slide in flight and settle shortly before they arrive.
        local slide = (d.slide or 0) * clamp((x - d.goal) / (1250 - d.goal) - 0.25, 0, 0.75) / 0.75
        for i, y in ipairs({ { 72, math.max(72, d.top + slide) }, { math.min(648, d.low + slide), 648 } }) do
            rects[i] = { x - d.half, y[1], x + d.half, y[2] }
        end
        return { rects = rects, x = x }
    end
    if e.sweep then
        -- One bar with one gap rides a long note from wall to wall.
        local s = e.sweep
        local x = s.from + (s.to - s.from) * clamp((t - e.time) / (e.stop - e.time), 0, 1)
        return { rects = { { x - 17, top, x + 17, s.y - s.half }, { x - 17, s.y + s.half, x + 17, bottom } }, round = true, x = x }
    end
    if e.disc then
        return { disc = e.disc }
    end
    if e.spot then
        local x, y = Route.at(e.route, t)
        return { spot = { x, y, e.spot } }
    elseif e.blocks then
        -- The blast crosses the room at once. Only shadows of standing blocks last.
        return { blocks = e.blocks, front = 80 + 1300 * clamp((t - e.time) / e.rise, 0, 1) }
    end
    if e.beams then
        -- Lamps turn before, during and after the strike with the same motion.
        local list, dt = {}, clamp(t - e.time, -0.9, e.hold)
        for i, b in ipairs(e.beams) do
            local a = b[3] + b[4] * dt
            list[i] = { b[1], b[2], cos(a), sin(a) }
        end
        return { beams = list, thick = e.thick * clamp((t - e.time) / e.rise, 0, 1) }
    end
    local u = e.rise and clamp((t - e.time) / e.rise, 0, 1) or 1
    if u < 1 and e.wedges then
        local wedges = {}
        for i, w in ipairs(e.wedges) do
            wedges[i] = { w[1], M.disc + (w[2] - M.disc) * u }
        end
        return { wedges = wedges }
    elseif u < 1 and e.band then
        local b = e.band
        return { band = { b[1], b[2], b[3], b[3] + (b[4] - b[3]) * u, b[5], b[6] } }
    elseif u < 1 and e.arcs then
        local arcs = {}
        for i, b in ipairs(e.arcs) do
            arcs[i] = { b[1], b[2], b[3], b[3] + (b[4] - b[3]) * u, b[5], b[6] }
        end
        return { arcs = arcs }
    elseif u < 1 and e.lines then
        return { lines = e.lines, thick = e.thick * u }
    end
    if u < 1 and e.rects then
        local rects = {}
        for i, r in ipairs(e.close and e.rects or {}) do
            -- Rows close from both walls and meet in the middle.
            local far = (r[3] - r[1]) / 2 * u
            rects[2 * i - 1] = { r[1], r[2], r[1] + far, r[4] }
            rects[2 * i] = { r[3] - far, r[2], r[3], r[4] }
        end
        for i, r in ipairs(e.close and {} or e.rects) do
            local far = (r[4] - r[2]) * math.max(0, t - e.time) / e.rise
            rects[i] = e.hang and { r[1], r[2], r[3], r[2] + far } or { r[1], r[4] - far, r[3], r[4] }
        end
        return { rects = rects, round = e.round }
    end
    return e
end

function M.danger(h, x, y, pad)
    if h.disc then
        return (x - h.disc[1]) ^ 2 + (y - h.disc[2]) ^ 2 < (h.disc[3] + pad) ^ 2
    end
    if h.band then
        local b = h.band
        local dx, dy = x - b[1], y - b[2]
        local r = math.sqrt(dx * dx + dy * dy)
        local off = math.abs((atan(dy, dx) - b[5] + pi) % (2 * pi) - pi)
        return r > b[3] - pad and r < b[4] + pad and off > b[6] - pad / math.max(1, r)
    end
    if h.arcs then
        for _, b in ipairs(h.arcs) do
            local dx, dy = x - b[1], y - b[2]
            local r = math.max(1, math.sqrt(dx * dx + dy * dy))
            if r > b[3] - pad and r < b[4] + pad then
                -- Angles run on past pi on the left side.
                local a = atan(dy, dx)
                local edge = pad / r
                a = a < b[5] - edge and a + 2 * pi or a
                if a < b[6] + edge then
                    return true
                end
            end
        end
        return false
    end
    if h.spot then
        return (x - h.spot[1]) ^ 2 + (y - h.spot[2]) ^ 2 > (h.spot[3] - pad) ^ 2
    elseif h.blocks then
        local dx, dy = x - 640, y - 84
        local r = math.max(1, math.sqrt(dx * dx + dy * dy))
        if r > h.front + pad then
            return false
        end
        local u = atan(dy, dx)
        for _, b in ipairs(h.blocks) do
            if r > b.far and math.abs(u - b.angle) < b.half - pad / r then
                return false
            end
        end
        return true
    end
    if h.beams then
        for _, b in ipairs(h.beams) do
            local dx, dy = x - b[1], y - b[2]
            if dx * b[3] + dy * b[4] > 0 and math.abs(dx * b[4] - dy * b[3]) < h.thick + pad then
                return true
            end
        end
        return false
    end
    if h.wedges then
        local dx, dy = x - 640, y - 360
        local r = math.sqrt(dx * dx + dy * dy)
        local u = atan(dy, dx)
        for _, w in ipairs(h.wedges) do
            local off = math.abs((u - w[1] + pi) % (2 * pi) - pi) - pi / M.slices
            if r < w[2] + pad and (off <= 0 or off < pi / 2 and r * sin(off) < pad) then
                return true
            end
        end
        return false
    elseif h.lines then
        for _, l in ipairs(h.lines) do
            if math.abs((x - l[1]) * l[3] + (y - l[2]) * l[4]) < h.thick + pad then
                return true
            end
        end
        return false
    end
    for _, r in ipairs(h.rects) do
        if h.round then
            -- The drawn edge is the edge that hurts, corners included.
            local dx, dy = x - clamp(x, r[1], r[3]), y - clamp(y, r[2], r[4])
            if dx * dx + dy * dy < pad * pad then
                return true
            end
        elseif x > r[1] - pad and x < r[3] + pad and y > r[2] - pad and y < r[4] + pad then
            return true
        end
    end
    return false
end
M.exit = exit
return M
