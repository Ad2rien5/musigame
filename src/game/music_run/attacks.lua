local balance = require("music_run.balance")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Signature = require("music_run.signature")
-- Each attack is one big shape and asks for one move. It is a wall with a
-- single opening, which lies where the melody leads at that moment.
local A = {}
local pi = math.pi
local atan = math.atan2 or math.atan

local spacing = { 92, 74, 58, 50, 44 }
-- Thicker walls look and feel heavier without adding a second direction.
local function rows(q)
    return math.min(q.twist and 2 or 4, 1 + math.floor(q.force * (0.8 + 0.55 * q.star)))
end
local function speed(q)
    return math.min(balance.speed, (165 + 16 * q.star) * (0.9 + 0.2 * q.force))
end
local function shot(e, x, y, angle, fast)
    e.shots[#e.shots + 1] = { x = x, y = y, dx = math.cos(angle), dy = math.sin(angle), speed = fast }
end

--- The ways an attack must leave open. A groove always leaves two.
local function ways(c, q)
    return q.scene.groove and c.plan.second and { c.plan.route, c.plan.second } or { c.plan.route }
end

--- Where both ways run while a strike burns.
local function traces(c, q, hold)
    local list = {}
    for i, way in ipairs(ways(c, q)) do
        list[i] = { width = way.width }
        for k = 0, 4 do
            list[i][k + 1] = { Route.at(way, q.time + hold * k / 4) }
        end
    end
    return list
end

--- Drop every shot that would ever enter the corridor. The hole in the shape is
-- the only hint. Nothing on screen points at it.
local function open(c, e, v)
    local kept = {}
    if e.item.twist then
        Machines.twist(c, e, v, e.item, e.item.step % 2 == 0 and 1 or -1)
    end
    Machines.finish(c, e, v)
    local origin, frames = v(c, "flowClock", e.time), {}
    for _, way in ipairs(ways(c, e.item)) do
        local t = e.time
        while t <= e.stop do
            local x, y = Route.at(way, t)
            frames[#frames + 1] = { clock = v(c, "flowClock", t), x = x, y = y, wide = way.width * way.width }
            t = t + 1 / 30
        end
    end
    for _, b in ipairs(e.shots) do
        local free = true
        for _, f in ipairs(frames) do
            local far = b.speed * (f.clock - origin)
            local near = f.clock < b.out and (b.x + b.dx * far - f.x) ^ 2 + (b.y + b.dy * far - f.y) ^ 2 < f.wide
            if near and f.clock >= (b.from or 0) then
                free = false
                break
            end
        end
        -- A bent path without its first part would appear from nowhere.
        b.cut = not free or b.parent and b.parent.cut
        if not b.cut then
            kept[#kept + 1] = b
        end
    end
    e.shots = kept
    return e
end

local function ring(c, q, v, kind, ox, oy, radius)
    local e = Machines.event(q, kind)
    e.shots, e.from = {}, { ox, oy, radius }
    local x, y = Route.at(c.plan.route, q.time + 1)
    local far = math.max(170, math.sqrt((x - ox) ^ 2 + (y - oy) ^ 2))
    local n = math.floor(2 * pi * far / spacing[q.star])
    local fast = Machines.arrive(c, v, q.time, speed(q), function(t)
        local px, py = Route.at(c.plan.route, t)
        return math.sqrt((px - ox) ^ 2 + (py - oy) ^ 2) - radius
    end)
    for row = 0, rows(q) - 1 do
        local r = radius - 27 * row
        for i = 0, n - 1 do
            local u = 2 * pi * (i + 0.5 * ((q.step + row) % 2)) / n
            shot(e, ox + r * math.cos(u), oy + r * math.sin(u), u, fast)
        end
    end
    return open(c, e, v)
end

local build = {}
--- The arena is the record. Slices burst from the label to the wall, except
-- where the route is riding. The mix sets how far each one reaches.
function build.turntable(c, q, v)
    local e, route = Machines.event(q, "slices"), c.plan.route
    e.wedges, e.rise = {}, 0.09
    e.hold = math.max(0.16, math.min(0.34, 0.5 * q.wait))
    e.stop = q.time + e.hold
    local half = pi / Machines.slices
    for i = 0, Machines.slices - 1 do
        local u, free = 2 * half * (i + 0.5), true
        for k = 0, 6 do
            local x, y = Route.at(route, q.time + e.hold * k / 6)
            local dx, dy = x - 640, y - 360
            local off = math.abs((atan(dy, dx) - u + pi) % (2 * pi) - pi) - half
            local r = math.sqrt(dx * dx + dy * dy)
            free = free and off > 0 and (off >= pi / 2 or r * math.sin(off) >= 1.35 * route.width)
        end
        if free then
            local edge = math.min(576 / math.abs(math.cos(u)), 288 / math.abs(math.sin(u)))
            e.wedges[#e.wedges + 1] = { u, edge * (0.94 + 0.12 * v(c, i % 2 == 0 and "vocals" or "other", q.time)) }
        end
    end
    return { e }
end

--- The snare cuts the whole room at once. Its sticks cross on every hit and
-- leave gaps between them, one of them on the route.
local function slash(c, q)
    local e, route = Machines.event(q, "snare"), c.plan.route
    local u = (q.step % 2 == 0 and 1 or -1) * (0.62 + 0.25 * q.force) + pi / 2
    local nx, ny = math.cos(u), math.sin(u)
    e.lines, e.thick, e.rise = {}, 30 + 4 * q.star, 0.07
    e.hold = 0.2
    e.stop = q.time + e.hold
    local lo, hi = math.huge, -math.huge
    for k = 0, 6 do
        local x, y = Route.at(route, q.time + e.hold * k / 6)
        local s = x * nx + y * ny
        lo, hi = math.min(lo, s), math.max(hi, s)
    end
    local pitch = 2 * e.thick + ({ 150, 125, 105, 92, 80 })[q.star]
    for side = -1, 1, 2 do
        for k = 0, 9 do
            local s = (side < 0 and lo or hi) + side * (route.width + e.thick + k * pitch)
            -- Keep only sticks that cross the arena.
            local near, far = math.huge, -math.huge
            for _, p in ipairs({ { 64, 72 }, { 1216, 72 }, { 64, 648 }, { 1216, 648 } }) do
                local d = p[1] * nx + p[2] * ny
                near, far = math.min(near, d), math.max(far, d)
            end
            local other = q.scene.groove and traces(c, q, e.hold)[2] or {}
            local free = true
            for _, p in ipairs(other) do
                free = free and math.abs(p[1] * nx + p[2] * ny - s) > other.width + e.thick
            end
            if s > near and s < far and free then
                e.lines[#e.lines + 1] = { s * nx, s * ny, nx, ny }
            end
        end
    end
    return { e }
end

--- The kick slams at once and keeps slamming, one zone farther on every beat,
-- so the ear can follow the wave as it walks across the room.
local function shock(c, q)
    local list, d, route, k = {}, Machines.drums.kick, c.plan.route, 0
    local deep = 122
    for _, t in ipairs(c.plan.steps) do
        if t > q.time - 0.05 and k < 6 and t < q.scene.clear then
            local e = Machines.event(q, "kick")
            t = k == 0 and q.time or t
            local near = d[3] + deep * k
            e.time, e.impactTime, e.launchTime = t, t, t
            e.warningTime = k == 0 and q.warningTime or t - 0.9
            e.rise, e.hold = 0.07, 0.2
            e.stop = t + e.hold
            local lo, hi, middle = 0, 0, nil
            for j = 0, 6 do
                local x, y = Route.at(route, t + e.hold * j / 6)
                local dx, dy = x - d[1], y - d[2]
                local r = math.max(1, math.sqrt(dx * dx + dy * dy))
                local u = atan(dy, dx)
                middle = middle or u
                local off = (u - middle + pi) % (2 * pi) - pi
                local room = math.asin(math.min(0.95, 1.35 * route.width / math.max(r, near)))
                lo, hi = math.min(lo, off - room), math.max(hi, off + room)
            end
            e.band = { d[1], d[2], near, near + deep, middle + (lo + hi) / 2, (hi - lo) / 2 }
            list[#list + 1] = e
            k = k + 1
        end
    end
    return list
end

--- The kick shocks the room, the snare cuts it, the hats rain.
function build.drumkit(c, q, v)
    if q.drum == "kick" and not c.plan.steps then
        local d = Machines.drums.kick
        return { ring(c, q, v, "kick", d[1], d[2], d[3]) }
    end
    if q.drum == "snare" or q.big then
        return slash(c, q)
    end
    if q.drum == "kick" then
        return shock(c, q)
    end
    local e = Machines.event(q, "hat")
    local fast = Machines.arrive(c, v, q.time, speed(q), function(t)
        local _, y = Route.at(c.plan.route, t)
        return y - 74
    end)
    e.shots = {}
    local n = math.floor(1152 / spacing[q.star])
    for row = 0, rows(q) - 1 do
        for i = 0, n do
            shot(e, 64 + 1152 * (i + 0.5 * (row % 2)) / n, 74 - 27 * row, pi / 2, fast)
        end
    end
    return { open(c, e, v) }
end

--- Columns slam upward everywhere except under the route.
function build.equalizer(c, q, v)
    local bars, route = Machines.event(q, "bars"), c.plan.route
    local n, width = Machines.columns, 1152 / Machines.columns
    bars.rects, bars.rise = {}, 0.09
    bars.hold = math.max(0.16, math.min(0.34, 0.5 * q.wait))
    bars.stop = q.time + bars.hold
    local lo, hi = math.huge, -math.huge
    for k = 0, 6 do
        local x = Route.at(route, q.time + bars.hold * k / 6)
        lo, hi = math.min(lo, x - route.width), math.max(hi, x + route.width)
    end
    local paths = q.scene.groove and traces(c, q, bars.hold) or {}
    local function crossed(x)
        for _, p in ipairs(paths[2] or {}) do
            if p[1] > x - paths[2].width and p[1] < x + width + paths[2].width then
                return true
            end
        end
    end
    local caps, fast = Machines.event(q, "caps"), speed(q)
    caps.shots = {}
    local first, last
    for i = 0, n - 1 do
        local x = 64 + i * width
        if (x + width <= lo or x >= hi) and not crossed(x) then
            local key = Machines.keys[i % #Machines.keys + 1]
            local h = 576 * math.min(0.94, 0.72 + 0.2 * v(c, key, q.time) + 0.04 * math.sin(i * 2 + q.step))
            bars.rects[#bars.rects + 1] = { x + 2, 648 - h, x + width - 2, 648 }
            shot(caps, x + width / 2, 648 - h, -pi / 2, fast)
        else
            first, last = first or i, i
        end
    end
    bars.safe = { first, last - first + 1 }
    open(c, caps, v)
    return #caps.shots > 0 and { bars, caps } or { bars }
end

--- The neck of a guitar. The strings the song plucks swell into bands and only
-- the ones around the route stay quiet. The one just left is always plucked.
function build.strings(c, q, v)
    local e, route = Machines.event(q, "string"), c.plan.route
    e.lines, e.thick, e.rise = {}, 40, 0.08
    e.hold = math.max(0.16, math.min(0.32, 0.5 * q.wait))
    e.stop = q.time + e.hold
    local lo, hi = math.huge, -math.huge
    for k = 0, 6 do
        local _, y = Route.at(route, q.time + e.hold * k / 6)
        lo, hi = math.min(lo, y), math.max(hi, y)
    end
    local room = e.thick + 0.95 * route.width
    local note = 7 - math.floor(1 + 5.99 * v(c, "pitch", q.time))
    local _, before = Route.at(route, q.time - math.min(1.2, q.wait))
    local edges = {}
    for i, y in ipairs(Machines.strings) do
        local free = y > lo - room and y < hi + room
        -- Quiet passages pluck single notes, loud ones strum the whole neck.
        local played = q.force > 0.35 or i == note or math.abs(y - before) < 90 or (i + q.step) % 3 == 0
        if not free and played then
            e.lines[#e.lines + 1] = { 640, y, 0, 1 }
            edges[#edges + 1] = y
        end
    end
    if #e.lines == 0 then
        -- The route sits in the middle of everything played: take the far string.
        local y = (lo + hi) / 2 < 360 and 600 or 120
        e.lines[1], edges[1] = { 640, y, 0, 1 }, y
    end
    local hard = q.star - 2
    if q.force <= math.max(0.3, 0.6 - 0.1 * hard) or q.step % 2 == 1 and (hard < 2 or q.force < 0.6) then
        return { e }
    end
    -- A strummed string throws its notes across the neck. Hard songs do it often.
    local spray = Machines.event(q, "notes")
    spray.shots = {}
    local n = math.floor(1152 / (1.15 * spacing[q.star]))
    for _, y in ipairs(edges) do
        local side = y < lo and 1 or -1
        for i = 0, n do
            if y == (side > 0 and edges[1] or edges[#edges]) then
                shot(spray, 64 + 1152 * (i + 0.5 * (q.step / 2 % 2)) / n, y, side * pi / 2, speed(q))
                spray.shots[#spray.shots].kind = "drop"
            end
        end
    end
    open(c, spray, v)
    return #spray.shots > 0 and { e, spray } or { e }
end

--- Stage lamps. Their beams turn with the route, pass close on both sides of it
-- and burn on the beat, so the player has to flow along with the lights.
function build.lasers(c, q)
    local e, route = Machines.event(q, "laser"), c.plan.route
    e.beams, e.thick, e.rise = {}, 13 + q.star, 0.07
    e.hold = math.max(0.2, math.min(0.45, 0.55 * q.wait))
    e.stop = q.time + e.hold
    local path = {}
    for k = 0, 8 do
        path[k] = { Route.at(route, q.time + e.hold * k / 8) }
    end
    local room = e.thick + ({ 1.2, 1.25, 1.2, 1.35, 1.8 })[q.star] * route.width
    local count = math.min(4, 2 + math.floor(q.force * (1.4 + 0.5 * q.star)))
    for n = 1, count do
        local ox = Machines.lamps[1 + (q.step * 2 + 2 * n) % 5]
        for side = -1, 1, 2 do
            for ring = 0, q.force > 0.5 and 1 or 0 do
                local off = room + ring * ({ 230, 200, 175, 165, 165 })[q.star]
                local function aim(k)
                    local dx, dy = path[k][1] - ox, path[k][2] - 72
                    local d = math.sqrt(dx * dx + dy * dy)
                    return atan(dy, dx) + side * math.asin(math.min(0.95, off / d))
                end
                local first, last = aim(0), aim(8)
                local clear = first > 0.06 and first < pi - 0.06
                for k = 0, 8 do
                    local u = first + (last - first) * k / 8
                    local dx, dy = path[k][1] - ox, path[k][2] - 72
                    clear = clear and math.abs(dx * math.sin(u) - dy * math.cos(u)) > e.thick + 0.95 * route.width
                end
                if clear then
                    e.beams[#e.beams + 1] = { ox, 72, first, (last - first) / e.hold }
                end
            end
        end
    end
    return { e }
end

--- A giant speaker blows across the whole room. Every blow has its own blocks:
-- one stands before the route, the others are honest but farther to run.
function build.cover(c, q, v)
    local e, route = Machines.event(q, "blast"), c.plan.route
    e.rise, e.hold = 0.12, 0.26
    e.stop, e.blocks = q.time + e.hold, {}
    local lo, hi, near, middle = 0, 0, math.huge, nil
    for k = 0, 8 do
        local x, y = Route.at(route, q.time + e.hold * k / 8)
        local dx, dy = x - 640, y - 84
        local r = math.sqrt(dx * dx + dy * dy)
        local u = atan(dy, dx)
        middle = middle or u
        local room = math.asin(math.min(0.95, 0.85 * route.width / r))
        lo, hi, near = math.min(lo, u - middle - room), math.max(hi, u - middle + room), math.min(near, r)
    end
    local function block(angle, half, far)
        e.blocks[#e.blocks + 1] = { angle = angle, half = half, far = far, seed = q.step + #e.blocks }
    end
    local half = ({ 1.3, 1.2, 1.3, 1.5, 1.7 })[q.star] * (hi - lo) / 2
    local mine = middle + (lo + hi) / 2
    block(mine, half, math.max(120, near - 95))
    -- Easy levels offer more places to hide.
    for k = 1, ({ 2, 2, 1, 1, 1 })[q.star] do
        local side = (q.step + k) % 2 == 0 and 1 or -1
        local angle = mine + side * (0.62 + 0.18 * ((q.step * 3 + k) % 3))
        if angle > 0.35 and angle < pi - 0.35 then
            block(angle, 0.8 * half, 250 + 40 * (q.step % 3))
        end
    end
    if q.star < 3 or q.step % 2 == 1 then
        return { e }
    end
    return { e, ring(c, q, v, "boom", 640, 84, 46) }
end

--- The lights are out. On every flash the dark burns and only the moving light
-- is safe. It is the one scene that shows where to go, because following it is
-- the task. Harder songs also send their own shots through the light.
function build.spot(c, q, v)
    local e = Machines.event(q, "dark")
    e.spot, e.route = Machines.light[q.star], c.plan.route
    e.hold = 0.2
    e.stop = q.time + e.hold
    if q.star < 2 or q.step % 2 == 1 then
        return { e }
    end
    local rain, s = Machines.event(q, "wind"), c.plan.signature
    rain.shots = {}
    local fast = Machines.arrive(c, v, q.time, 0.8 * speed(q), function(t)
        local _, y = Route.at(c.plan.route, t)
        return y - 74
    end)
    for _, b in ipairs(Signature.curtain(s, 1.2 * spacing[q.star], q.step)) do
        shot(rain, b[1], 74 - b[2], pi / 2, fast)
        rain.shots[#rain.shots].kind = Signature.sprite[s.family]
    end
    return { e, open(c, rain, v) }
end

-- --------------------------------------------------------------- The groove

--- Columns take the voices of the kit. The kick lifts a block from the floor, the
-- snare drops two from the ceiling and the hat flicks a single short one.
local function columns(c, q, v)
    local e = Machines.event(q, "bars")
    local n, width = Machines.columns, 1152 / Machines.columns
    e.rects, e.rise, e.hold, e.hang = {}, 0.07, 0.17, q.drum == "snare"
    e.stop = q.time + e.hold
    local paths = traces(c, q, e.hold)
    local tall = 576 * (q.drum == "kick" and 0.86 or q.drum == "snare" and 0.7 or 0.45)
    local function add(i)
        i = i % n
        local x = 64 + i * width
        local top, low = e.hang and 72 or 648 - tall, e.hang and 72 + tall or 648
        for _, path in ipairs(paths) do
            for _, p in ipairs(path) do
                if p[1] > x - path.width and p[1] < x + width + path.width and p[2] > top - path.width and p[2] < low + path.width then
                    return
                end
            end
        end
        for _, old in ipairs(e.rects) do
            if old[1] == x + 2 then
                return
            end
        end
        e.rects[#e.rects + 1] = { x + 2, top, x + width - 2, low }
    end
    -- A loud scene fills more of the room, a quiet one leaves it wide.
    local want = ({ kick = { 3, 3, 3, 4, 4 }, snare = { 2, 2, 2, 3, 3 }, hat = { 1, 1, 1, 1, 1 } })[q.drum][q.star]
    want = want + (q.force > 0.55 and q.star > 1 and 1 or q.force < 0.35 and want > 2 and -1 or 0)
    local first = q.seed * 5 + q.nth * 3
    for k = 0, n - 1 do
        if #e.rects < want then
            -- Kicks stay together, or in two blocks on hard songs. Snares spread out.
            add(first + (q.drum == "snare" and 3 * k or q.star > 3 and k + 2 * math.floor(k / 2) or k))
        end
    end
    if q.drum == "hat" or q.force < 0.45 or #e.rects == 0 then
        return { e }
    end
    -- Hot columns throw their caps on, across the free half of the room.
    local caps, fast = Machines.event(q, "caps"), speed(q)
    caps.shots = {}
    local many = q.star > 3 and 3 or q.star > 1 and 2 or 1
    for _, b in ipairs(e.rects) do
        for k = 1, many do
            local lean = many > 1 and 0.5 * ((k - 1) / (many - 1) - 0.5) or 0
            shot(caps, (b[1] + b[3]) / 2, e.hang and b[4] or b[2], (e.hang and 1 or -1) * pi / 2 + lean, fast)
        end
    end
    open(c, caps, v)
    return #caps.shots > 0 and { e, caps } or { e }
end

--- One zone around the kick drum per kick, one step farther each time. The arcs
-- stop where a way crosses the zone. Easy songs only fill one half of it, loud
-- scenes of harder songs strike a second zone with it.
local function zone(c, q)
    local d, e = Machines.drums.kick, Machines.event(q, "kick")
    e.rise, e.hold, e.arcs = 0.07, 0.18, {}
    e.stop = q.time + e.hold
    local side = (q.seed + q.nth) % 2 == 0
    local paths = traces(c, q, e.hold)
    local function ring(k, left)
        local near = d[3] + 118 * k
        local from, to = -0.25, pi + 0.25
        if q.star < 4 or q.force < 0.35 then
            from, to = left and -0.25 or 0.42 * pi, left and 0.58 * pi or pi + 0.25
        end
        local holes = {}
        for _, path in ipairs(paths) do
            for _, p in ipairs(path) do
                local dx, dy = p[1] - d[1], p[2] - d[2]
                local r = math.sqrt(dx * dx + dy * dy)
                if r > near - path.width and r < near + 118 + path.width then
                    local room = math.asin(math.min(0.95, 1.25 * path.width / math.max(r, near, 1)))
                    holes[#holes + 1] = { atan(dy, dx) - room, atan(dy, dx) + room }
                end
            end
        end
        table.sort(holes, function(a, b)
            return a[1] < b[1]
        end)
        holes[#holes + 1] = { to, to }
        for _, h in ipairs(holes) do
            if h[1] - from > 0.12 then
                e.arcs[#e.arcs + 1] = { d[1], d[2], near, near + 118, from, math.min(to, h[1]) }
            end
            from = math.max(from, h[2])
        end
    end
    local k = (q.seed + q.nth) % 4
    ring(k, side)
    if q.force > 0.55 and q.star > 1 then
        ring((k + 2) % 4, not side)
    end
    return { e }
end

--- The snare swings its sticks, always at the same places of the pattern.
local function sticks(c, q)
    local e = Machines.event(q, "snare")
    local u = ((q.seed + q.nth) % 2 == 0 and 1 or -1) * (0.5 + 0.3 * q.force) + pi / 2
    local nx, ny = math.cos(u), math.sin(u)
    e.lines, e.thick, e.rise, e.hold = {}, 26 + 3 * q.star, 0.07, 0.17
    e.stop = q.time + e.hold
    local paths = traces(c, q, e.hold)
    local near, far = math.huge, -math.huge
    for _, p in ipairs({ { 64, 72 }, { 1216, 72 }, { 64, 648 }, { 1216, 648 } }) do
        local s = p[1] * nx + p[2] * ny
        near, far = math.min(near, s), math.max(far, s)
    end
    for k = 0, 11 do
        local s = near + (far - near) * (0.12 + 0.76 * ((0.37 * q.seed + 0.29 * q.nth + 0.41 * k) % 1))
        local free = #e.lines < (q.star > 3 and 3 or 2)
        for _, path in ipairs(paths) do
            for _, p in ipairs(path) do
                free = free and math.abs(p[1] * nx + p[2] * ny - s) > path.width + e.thick
            end
        end
        for _, l in ipairs(e.lines) do
            free = free and math.abs(l[1] * nx + l[2] * ny - s) > 2 * e.thick + 90
        end
        if free then
            e.lines[#e.lines + 1] = { s * nx, s * ny, nx, ny }
        end
    end
    return { e }
end

--- The hi-hat is light: a small spray of shots, turned a little on every hit.
local function spray(c, q, v)
    local e, d = Machines.event(q, "hat"), Machines.drums.hat
    e.shots, e.from = {}, { d[1], d[2], d[3] }
    local n = 3 + q.star
    for i = 1, n do
        local u = pi * (0.2 + 0.66 * ((i - 0.5) / n + 0.13 * (q.nth % 3) - 0.1))
        shot(e, d[1] + d[3] * math.cos(u), d[2] + d[3] * math.sin(u), u, 0.95 * speed(q))
    end
    return { open(c, e, v) }
end

local function play(c, q, v)
    if q.machine == "equalizer" then
        return columns(c, q, v)
    end
    if q.drum == "kick" then
        return zone(c, q)
    elseif q.drum == "hat" then
        return spray(c, q, v)
    end
    local list = sticks(c, q)
    if q.star > 2 and q.force > 0.5 then
        list[2] = spray(c, q, v)[1]
    end
    return list
end

--- During the drop the arena flies. Walls come in from the right and each one
-- arrives on its beat. Hard hits leave a gate, softer ones only a half wall.
function build.rush(c, q, v)
    local e, route = Machines.event(q, "wall"), c.plan.route
    local launch, land = v(c, "flowClock", q.time), v(c, "flowClock", q.arrive)
    local goal = Route.at(route, q.arrive)
    local d = { goal = goal, clock = land, half = 20, speed = (1250 - goal) / math.max(0.2, land - launch) }
    local lo, hi, t = math.huge, -math.huge, q.time
    while true do
        local x, y = Route.at(route, t)
        local wall = goal + d.speed * (land - v(c, "flowClock", t))
        if math.abs(wall - x) < d.half + 40 then
            lo, hi = math.min(lo, y), math.max(hi, y)
        end
        if wall < 30 or t > q.arrive + 2 then
            break
        end
        t = t + 1 / 60
    end
    local room = ({ 1.05, 0.98, 0.86, 0.92, 0.95 })[q.star] * route.width
    d.top, d.low = lo - room, hi + room
    if q.star > 1 and q.step % 3 == 0 and not q.soft then
        -- It always slides toward the middle of the room, never out of sight.
        d.slide = ((d.top + d.low) / 2 < 360 and 1 or -1) * (110 + 22 * q.star)
    end
    if q.soft then
        -- Leave the nearer side open, so half walls still ask for a move.
        if d.top - 72 < 648 - d.low then
            d.top = 72
        else
            d.low = 648
        end
    end
    e.gate, e.stop, e.impactTime = d, math.min(t, q.scene.clear), q.arrive
    e.rects = Machines.shape(e, q.time, launch).rects
    if q.star < 2 or q.star < 3 and q.step % 2 == 1 then
        return { e }
    end
    -- The song's own shots stream by between the gates. Their front is the melody.
    local wind, s = Machines.event(q, "wind"), c.plan.signature
    wind.shots = {}
    local fast = Machines.arrive(c, v, q.time, 0.9 * balance.speed, function(at)
        return 1214 - Route.at(route, at)
    end)
    for _, b in ipairs(Signature.curtain(s, 2 * spacing[q.star], q.step)) do
        shot(wind, 1214 + b[2], 80 + 560 * (b[1] - 64) / 1152, pi, fast)
        wind.shots[#wind.shots].kind = Signature.sprite[s.family]
    end
    return { e, open(c, wind, v) }
end

--- The song's own pattern unfolds one layer per step. Every layer is cut around
-- the route like any other attack. At the climax alternate layers bend.
local function signature(c, q, v)
    local s, list = c.plan.signature, {}
    local ox, oy, radius = Machines.origin(q.machine)
    for k, at in ipairs(q.layers) do
        local family = q.duet and k % 2 == 0 and s.second or s.family
        local item = { step = q.step + k, twist = k % 2 == 1 and q.twist or false, time = at, turn = false }
        for _, t in ipairs(item.twist and c.plan.steps or {}) do
            if t >= at + 0.5 and t < math.min(at + 1.1, q.scene.clear) then
                item.turn = item.turn or t
            end
        end
        item.twist = item.twist ~= "needle" and item.turn and item.twist or false
        setmetatable(item, { __index = q })
        local e = Machines.event(q, "signature")
        e.item, e.shots, e.family = item, {}, family
        e.time, e.impactTime, e.launchTime = at, at, at
        e.warningTime = q.warningTime + at - q.time
        local flat = family == "wave" and q.machine ~= "turntable"
        local origin = v(c, "flowClock", at)
        local shape = flat and Signature.curtain(s, 1.15 * spacing[q.star], k) or Signature.layer(s, family, q.star, k)
        local fan = not flat and Machines.fans[q.machine]
        for _, b in ipairs(fan and shape or {}) do
            b[1] = fan[1] + fan[2] * b[1] / (2 * pi)
        end
        local function pace(u)
            local best, value = math.huge, 1
            for _, b in ipairs(shape) do
                local off = math.abs((b[1] - u + pi) % (2 * pi) - pi)
                if off < best then
                    best, value = off, b[3]
                end
            end
            return value
        end
        local fast = Machines.arrive(c, v, at, 0.85 * speed(q), function(t)
            local x, y = Route.at(c.plan.route, t)
            if flat then
                return y - 74
            end
            return (math.sqrt((x - ox) ^ 2 + (y - oy) ^ 2) - radius) / pace(atan(y - oy, x - ox))
        end)
        e.from = not flat and { ox, oy, radius } or nil
        for _, b in ipairs(shape) do
            local u = flat and pi / 2 or b[1]
            local dx, dy, own = math.cos(u), math.sin(u), fast * (b[3] or 1)
            local px, py = flat and b[1] or ox + radius * dx, flat and 74 or oy + radius * dy
            shot(e, px - b[2] * dx, py - b[2] * dy, u, own)
            -- Later shots leave the source later. They never start behind it.
            local x = e.shots[#e.shots]
            x.kind, x.pace = Signature.sprite[family], b[3]
            if b[2] > 0 then
                x.from, x.px, x.py = origin + b[2] / own, px, py
            end
        end
        list[k] = open(c, e, v)
    end
    return list
end

--- The body of the turntable and of the kick drum stay hot for the scene.
local function body(q)
    local d = q.machine == "turntable" and { 640, 360, Machines.disc }
        or q.machine == "drumkit" and Machines.drums.kick
    if not d then
        return nil
    end
    local e = Machines.event(q, "disc")
    e.disc, e.stop = d, q.scene.clear
    return e
end

function A.make(a, q, v)
    local list = (q.layers and signature or q.groove and not q.big and play or build[q.machine])(a.chart, q, v)
    if a.hot ~= q.scene then
        a.hot = q.scene
        list[#list + 1] = body(q)
    end
    for i, e in ipairs(list) do
        e.scored = i == 1
        e.life = e.stop - e.time
    end
    return list
end
return A
