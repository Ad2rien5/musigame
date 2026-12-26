local balance = require("music_run.balance")
-- Authored attacks. The song decides when a machine acts and how hard, never
-- what it does. Geometry is locked at the call, one bar before the answer.
local M = {}
local sin, cos, pi = math.sin, math.cos, math.pi
local atan = math.atan2 or math.atan
local left, right, top, bottom = 64, 1216, 72, 648
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

M.info = {
    turntable = { name = "TURNTABLE", hint = "Follow the gap around the record" },
    drumkit = { name = "DRUM KIT", hint = "Kick bursts, snare aims, hats rain" },
    equalizer = { name = "EQUALIZER", hint = "Stand on the low columns" },
}
-- One extra idea per scene, never two.
M.twists = {
    needle = "Needles fly fast and straight",
    split = "Big shots burst on the beat",
    turn = "Shots bend on the beat",
    homing = "Hunters turn to you on every beat",
    tweeter = "Tweeters flee when you come close",
    swarm = "The swarm gathers, then bursts",
}
-- Living enemies answer on beats the machine leaves free.
M.guests = { homing = true, tweeter = true, swarm = true }
-- Stars unlock ideas. The first number picks the machine, 1 is the headliner.
-- New phrases walk down the list, so a level teaches before it combines.
M.ladder = {
    { { 1 }, { 1, "needle" } },
    { { 1 }, { 1, "homing" }, { 1, "needle" } },
    { { 1 }, { 2 }, { 1, "tweeter" }, { 1, "split" }, { 2, "homing" } },
    { { 1 }, { 2 }, { 1, "swarm" }, { 1, "turn" }, { 2, "tweeter" }, { 1, "homing" } },
    { { 1 }, { 2, "turn" }, { 1, "swarm" }, { 3, "split" }, { 1, "homing" }, { 2, "tweeter" }, { 1, "split" } },
}
M.finale = { "needle", "homing", "split", "swarm", "swarm" }

--- The balance of the mix casts the machines, so a song always keeps its own.
-- Centre and spread come from 32 varied recordings and only level the scales.
function M.cast(z)
    local sum = z.drums + z.bass + z.vocals + z.other + 1e-6
    local list = {
        { "drumkit", (z.drums / sum - 0.174) / 0.058 },
        { "equalizer", (z.bass / sum - 0.262) / 0.073 },
        { "turntable", ((z.vocals + z.other) / sum - 0.565) / 0.102 },
    }
    table.sort(list, function(a, b)
        return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
    end)
    return { list[1][1], list[2][1], list[3][1] }
end
M.disc = 72
M.columns = 8
M.drums = { kick = { 640, 150, 58 }, snare = { 390, 122, 38 }, hat = { 890, 122, 40 } }

function M.origin(name)
    if name == "turntable" then
        return 640, 360
    elseif name == "drumkit" then
        return 640, 150
    end
    return 640, 84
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

local event = M.event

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
local function twist(c, e, v, q, spin)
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
            local fan = kind == "turn" and { spin * 0.85 }
                or i % 4 == 2 and (q.star == 5 and fans.burst or fans.split)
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
    e.stop = math.min(i / c.fps, e.scene.clear)
    e.motion, e.endTime, e.life = "Pulse", e.stop, e.stop - e.time
    return e
end

local finish = M.finish

--- Drop every other shot, keeping bent paths whole.
function M.thin(e)
    local kept, n = {}, 0
    for _, b in ipairs(e.shots) do
        n = n + (b.from and 0 or 1)
        if n % 2 == 1 then
            kept[#kept + 1] = b
        end
    end
    e.shots, e.thinned = kept, true
end

function M.shoot(p, e, x, y, angle, speed)
    if (x - p.x) ^ 2 + (y - p.y) ^ 2 > 150 ^ 2 then
        e.shots[#e.shots + 1] =
            { x = x, y = y, dx = cos(angle), dy = sin(angle), speed = math.min(speed, balance.speed) }
    end
end

local shoot = M.shoot
local build = {}
function build.turntable(a, q, v, act)
    local p, star, force = a.player, q.star, q.force
    local e = event(q, "groove")
    e.shots = {}
    if not act.angle then
        local side = q.scene.index % 2 == 0 and 1 or -1
        act.angle, act.spin = atan(p.y - 360, p.x - 640) + side * 0.5, side
    else
        if q.first and q.unit % 3 == 0 then
            act.spin = -act.spin
        end
        act.angle = act.angle + act.spin * math.min(0.42 + 0.05 * star, 0.8 * q.wait)
    end
    local gap = ({ 0.6, 0.5, 0.42, 0.36, 0.32 })[star]
    local bent = q.twist == "split" or q.twist == "turn"
    local n, rows = 22 + 3 * star, math.min(bent and 2 or 3, 1 + math.floor(force * 1.6 + 0.5), math.max(1, math.floor((a.room or 300) / 40)))
    local speed = (165 + 12 * star) * (0.9 + 0.2 * force)
    for row = 0, rows - 1 do
        for j = 0, n - 1 do
            local u = act.angle + 2 * pi * (j + 0.5 * (row % 2)) / n
            local off = math.abs((u - act.angle + pi) % (2 * pi) - pi)
            if off > gap then
                local r = M.disc + 26 - 26 * row
                shoot(p, e, 640 + r * cos(u), 360 + r * sin(u), u, speed)
            end
        end
    end
    e.angle, e.gap = act.angle, gap
    twist(a.chart, e, v, q, act.spin)
    finish(a.chart, e, v)
    if act.disc then
        return { e }
    end
    -- The record itself is hot for the rest of the scene.
    act.disc = event(q, "disc")
    act.disc.disc, act.disc.stop = true, q.scene.clear
    return { e, act.disc }
end

--- Every drum has its own shape, so the ear can tell what is coming.
-- The kick bursts a full ring, the snare aims a fan, the hats rain a row.
function build.drumkit(a, q, v, act)
    local p, star, force = a.player, q.star, q.force
    local e, drum = event(q, q.drum), M.drums[q.drum]
    e.shots, e.drum = {}, q.drum
    act.hits = (act.hits or 0) + 1
    local room = a.room or 300
    if q.drum == "hat" then
        local n = 8 + star
        local gap = (right - left) / n
        for i = 0, n do
            for k = 0, force > 0.6 and room > 60 and 1 or 0 do
                local x = left + gap * (i + 0.5 * (act.hits % 2))
                shoot(p, e, x, top + 4 - 30 * k, pi / 2, 165 + 10 * star)
            end
        end
        twist(a.chart, e, v, q, act.hits % 2 == 0 and 1 or -1)
        return { finish(a.chart, e, v) }
    end
    -- A player hugging one drum is answered by the drum farthest away.
    if (p.x - drum[1]) ^ 2 + (p.y - drum[2]) ^ 2 < 200 ^ 2 then
        drum = p.x < 640 and M.drums.hat or M.drums.snare
    end
    local x, y = drum[1], drum[2]
    e.from = drum
    if q.drum == "kick" then
        local n = 20 + 3 * star
        local rows = math.max(1, math.min(1 + math.floor(force * 2 + 0.3), math.floor(room / n)))
        for row = 0, rows - 1 do
            for j = 0, n - 1 do
                local u = 2 * pi * (j + 0.5 * ((row + act.hits) % 2)) / n
                shoot(p, e, x, y, u, 225 - 28 * row)
            end
        end
    else
        local half = 1 + math.floor(star / 2)
        local aim = atan(p.y - y, p.x - x)
        e.aim, e.half, e.step = aim, half, 0.2
        for k = 0, 1 + math.floor((star > 3 and 2 or 1.2) * force) do
            for i = -half, half do
                shoot(p, e, x, y, aim + e.step * i, 245 - 24 * k)
            end
        end
    end
    twist(a.chart, e, v, q, act.hits % 2 == 0 and 1 or -1)
    return { finish(a.chart, e, v) }
end

function build.equalizer(a, q, v, act)
    local p, star, c = a.player, q.star, a.chart
    local width = (right - left) / M.columns
    local size = (star < 5 or q.twist or q.scene.guest) and 3 or 2
    local last = M.columns - size
    if not act.column then
        act.dir = q.scene.index % 2 == 0 and 1 or -1
        act.column = clamp(math.floor((p.x - left) / width) + 2 * act.dir, 0, last)
    else
        local step = math.max(1, math.min(size, math.floor((star < 5 and 0.54 or 0.62) * 430 * q.wait / width + 0.4)))
        if act.column + act.dir * step < 0 or act.column + act.dir * step > last then
            act.dir = -act.dir
        end
        act.column = clamp(act.column + act.dir * step, 0, last)
    end
    local bars, e = event(q, "bars"), event(q, "caps")
    bars.rects, bars.safe = {}, { act.column, size }
    e.shots = {}
    local keys = { "bass", "kick", "bass", "snare", "vocals", "other", "snare", "hat" }
    for i = 0, M.columns - 1 do
        local x = left + i * width
        if i < act.column or i >= act.column + size then
            local h = (bottom - top) * clamp(0.64 + 0.24 * v(c, keys[i + 1], q.time) + 0.05 * sin(i * 2 + q.step), 0, 0.92)
            bars.rects[#bars.rects + 1] = { x + 3, bottom - h, x + width - 3, bottom }
            local n = 1 + math.floor(q.force * (star == 5 and 3.4 or 2.4))
            -- Blocks leave the column one above the other, like stacked level lights.
            for j = 1, n do
                for k = 0, math.min(1 + math.floor(2 * q.force), math.floor((a.room or 300) / 20)) do
                    shoot(p, e, x + width * (j - 0.5) / n, bottom - h + 30 * k, -pi / 2, 160 + 10 * star)
                end
            end
        end
    end
    bars.rise = 0.09
    bars.hold = clamp(0.5 * q.wait, 0.16, 0.34)
    bars.stop = q.time + bars.hold
    local list = { bars }
    if #e.shots > 0 then
        twist(c, e, v, q, -act.dir)
        list[2] = finish(c, e, v)
    end
    return list
end

function M.attack(a, q, v)
    if not a.act or a.act.scene ~= q.scene then
        a.act = { scene = q.scene }
    end
    -- A burst triples part of its volley later, so it starts with fewer shots.
    if q.twist == "split" and a.room then
        a.room = a.room * 0.6
    end
    local list = build[q.machine](a, q, v, a.act)
    for i, e in ipairs(list) do
        e.scored = i == 1
        e.life = e.stop - e.time
    end
    return list
end

function M.shape(e, t)
    if e.disc then
        return { disc = M.disc }
    end
    if e.rise and t < e.time + e.rise then
        local rects = {}
        for i, r in ipairs(e.rects) do
            rects[i] = { r[1], r[4] - (r[4] - r[2]) * math.max(0, t - e.time) / e.rise, r[3], r[4] }
        end
        return { rects = rects }
    end
    return e
end

function M.danger(h, x, y, pad)
    if h.disc then
        return (x - 640) ^ 2 + (y - 360) ^ 2 < (M.disc + pad) ^ 2
    end
    for _, r in ipairs(h.rects) do
        if x > r[1] - pad and x < r[3] + pad and y > r[2] - pad and y < r[4] + pad then
            return true
        end
    end
    return false
end
return M
