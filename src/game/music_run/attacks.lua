local balance = require("music_run.balance")
local Show = require("music_run.show")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
-- The three rests between the bullet patterns: cover, spotlight and gates. Each
-- one is a big shape with a single way out, which lies on the composed route.
-- Everything else a scene fires comes from the show.
local A = {}
local pi = math.pi
local atan = math.atan2 or math.atan

local build = {}
--- A giant speaker blows across the whole room. Every blow has its own blocks:
-- one stands before the route, the others are honest but farther to run.
function build.cover(c, q)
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
    local half = ({ 1.3, 1.2, 1.3, 1.5, 1.7 })[q.star]
        * (hi - lo)
        / 2
        * balance.modes[c.mode or "normal"].room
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
    return e
end

--- The lights are out. On every flash the dark burns and only the moving light
-- is safe. It is the one scene that shows where to go, because following it is
-- the task.
function build.spot(c, q)
    local e = Machines.event(q, "dark")
    e.spot, e.route = Machines.glow(c, q.star), c.plan.route
    e.hold = 0.2
    e.stop = q.time + e.hold
    return e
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
    local room = ({ 1.05, 0.98, 0.86, 0.92, 0.95 })[q.star]
        * route.width
        * balance.modes[c.mode or "normal"].room
    d.top, d.low = lo - room, hi + room
    if q.star > 1 and q.step % 3 == 0 and not q.soft and c.mode ~= "easy" then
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
    return e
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

--- The place where the player stands now. It stays there when they leave.
local function trap(a, q)
    local e, rule = Machines.event(q, "trap"), balance.coach.trap
    e.disc = { a.player.x, a.player.y, rule.size }
    e.stop = q.time + rule.hold
    e.life = rule.hold
    return e
end

function A.make(a, q, v)
    if q.shot == "trap" then
        return { trap(a, q) }
    end
    local list = { q.scene.special and not q.shot and build[q.machine](a.chart, q, v) or Show.make(a, q, v) }
    if a.hot ~= q.scene then
        a.hot = q.scene
        list[#list + 1] = body(q)
    end
    for i, e in ipairs(list) do
        e.scored = i == 1 and q.shot ~= "aim"
        e.life = e.stop - e.time
    end
    return list
end

return A
