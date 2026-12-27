package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local I = require("music_run.impact")
local J = require("vendor.json")
-- The earlier machines stay tested although the game now plays steps.
local function classic(c)
    c.classic = true
    return c
end
local B = require("music_run.barrage")
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local raw = f:read("*a")
f:close()
local c = M.compile(classic(J.decode(raw)))
local plan = c.plan
assert(plan.finish <= c.duration and plan.start >= 0 and plan.finish - plan.start > 20)
assert(#plan.events > 6 and plan.profile.version == 18)
local again = M.compile(classic(J.decode(raw))).plan
for i, q in ipairs(plan.events) do
    assert(q.pattern == again.events[i].pattern and q.impactTime == again.events[i].impactTime)
    assert(q.warningTime <= q.time - 0.899 and q.scene.machine == q.machine)
    assert(q.time < (q.scene.leave or q.scene.clear), "a special scene gets an empty room")
end
local a = M.new(c, plan.start, c.duration)
assert(a.hp == 6)
local q = {
    phase = plan.parts[1],
    motion = "Hunter",
    pattern = "needle",
    time = 2,
    launchTime = 2,
    impactTime = 2.9,
    warningTime = 1,
}
local rain = B.make(a, q, "crystal", 5, 1, M.value, 170)
assert(#rain.shots == 18)
local e = B.make(a, q, "needle", 2, 0.5, M.value, 10)
assert(I.lock(a, e, q))
a.player.x = 90
local point = M.shape(c, e, q.impactTime).shots[1]
assert(math.abs(point.x - 640) < 0.001 and math.abs(point.y - 360) < 0.001)
local expected
for _, fps in ipairs({ 30, 60, 144 }) do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    local impacts, seen = {}, {}
    for frame = 1, math.ceil((plan.finish - plan.start) * fps) do
        M.update(g, plan.start + frame / fps, 0, 0)
        local active = 0
        for _, event in ipairs(g.active) do
            if g.time >= event.time and not event.machine then
                active = active + 1
            end
            if g.time >= event.impactTime and not seen[event] then
                assert(g.time - event.impactTime <= 0.05)
                seen[event] = true
                impacts[#impacts + 1] = event.kind
            end
        end
        assert(active <= 2)
        assert(require("music_run.orchestra").live(g, g.time, M.value) <= 420)
    end
    assert(#impacts > 5 and g.time == plan.finish)
    local key = table.concat(impacts, ",")
    assert(not expected or expected == key)
    expected = key
end
local O = require("music_run.orchestra")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Attacks = require("music_run.attacks")
-- Special scenes write their way out first. On every star it never needs more
-- than 70% of the player's speed and the same song gives the same level.
for star = 1, 5 do
    local paths = {}
    for take = 1, 2 do
        local g = M.compile(classic(J.decode(raw)))
        g.plan.profile.difficulty = star
        g.plan.events = O.compose(g, g.plan, M.value)
        for _, scene in ipairs(g.plan.scenes) do
            assert(Machines.info[scene.machine] and scene.clear <= scene.stop and scene.time < scene.clear)
        end
        assert(g.plan.scenes[1].machine == g.plan.cast[1])
        -- A level opens low, peaks later and comes down. The shots follow it.
        local all, top = g.plan.scenes, g.plan.climax
        local function pace(s)
            return (M.value(g, "flowClock", s.stop) - M.value(g, "flowClock", s.time)) / (s.stop - s.time)
        end
        assert(all[1].heat < 0.45 and not all[1].guest and not all[1].twist)
        assert(top.index > 1 and top.heat > all[1].heat + 0.25 and top.heat > all[#all].heat)
        assert(pace(top) > 1.2 * pace(all[1]) and pace(top) <= 1)
        local list = {}
        for _, point in ipairs(g.plan.route.points) do
            list[#list + 1] = string.format("%.3f:%.1f:%.1f", point.time, point.x, point.y)
        end
        paths[take] = table.concat(list, " ")
        if take == 1 then
            local a = M.new(g, g.plan.start, g.duration)
            local px, py = Route.at(g.plan.route, a.from)
            for k = 1, math.floor((a.finish - a.from) * 60) do
                local t = a.from + k / 60
                local x, y = Route.at(g.plan.route, t)
                assert((x - px) ^ 2 + (y - py) ^ 2 <= (302 / 60) ^ 2 and x > 80 and x < 1200 and y > 88 and y < 632)
                px, py, a.player.x, a.player.y, a.score.flow = x, y, x, y, 0
                M.update(a, t, 0, 0)
                for _, e in ipairs(a.active) do
                    for _, b in ipairs(e.shots or {}) do
                        assert(b.speed <= 250)
                    end
                end
            end
            -- Patterns are never cut, so only special scenes promise this way.
            for name in pairs(a.damage or {}) do
                assert(name ~= "rush" and name ~= "cover" and name ~= "spot", "star " .. star .. " hit by " .. name)
            end
        end
    end
    assert(paths[1] == paths[2])
end
-- Standing still is not a plan: the machine or a visiting Tweeter gets there.
do
    local g = M.new(c, plan.start, c.duration)
    M.update(g, math.min(plan.finish, plan.start + 40), 0, 0)
    assert(g.memory.hits > 1 and g.notice and g.lastAim)
end
-- The danger has to reach the player on a step of the song, not just leave on one.
do
    local reached, onStep = 0, 0
    local g = M.new(c, plan.start, c.duration)
    for _, cue in ipairs(plan.events) do
        for _, e in ipairs(not cue.support and Attacks.make(g, cue, M.value) or {}) do
            local d, b = e.from, e.shots and e.shots[1]
            if d and b then
                local origin = M.value(c, "flowClock", e.time)
                for t = e.time, e.stop, 0.01 do
                    local x, y = Route.at(plan.route, t)
                    if d[3] + b.speed * (M.value(c, "flowClock", t) - origin) >= math.sqrt((x - d[1]) ^ 2 + (y - d[2]) ^ 2) then
                        local near = math.huge
                        for _, s in ipairs(plan.steps) do
                            near = math.min(near, math.abs(t - s - 0.05))
                        end
                        reached, onStep = reached + 1, onStep + (near <= 0.08 and 1 or 0)
                        break
                    end
                end
            end
        end
    end
    assert(reached == 0 or onStep / reached >= 0.9, onStep .. "/" .. reached)
end
-- A split or bend starts exactly where its parent ends, and only one part hurts.
local real = c.plan.route
c.plan.route = { points = { { time = 0, x = -900, y = -900 } }, width = 1 }
for _, name in ipairs({ "turntable", "drumkit", "strings", "lasers" }) do
    for _, kind in ipairs({ "split", "turn" }) do
        local g = M.new(c, plan.start, c.duration)
        local scene = { index = 1, clear = plan.start + 20, stop = plan.start + 21, machine = name }
        local at = plan.start + 5
        local cue = { machine = name, scene = scene, phase = plan.parts[1], star = 4, force = 0.8, unit = 0, step = 1 }
        cue.step = 2
        cue.wait, cue.drum, cue.time, cue.warningTime = 0.6, "kick", at, at - 1
        cue.layers = { at }
        local e
        for _, x in ipairs(Attacks.make(g, cue, M.value)) do
            e = x.shots and x or e
        end
        for _, x in ipairs(e.shots) do
            x.out = nil
        end
        cue.twist, cue.turn = kind, at + 0.6
        Machines.twist(c, e, M.value, cue, 1)
        Machines.finish(c, e, M.value)
        local clock = M.value(c, "flowClock", cue.turn)
        local h, parts, parent = M.shape(c, e, cue.turn, true), 0, nil
        for _, b in ipairs(h.shots) do
            local x, y = b.x + b.dx * h.distance, b.y + b.dy * h.distance
            if b.from ~= clock then
                parent = { x = x, y = y }
            else
                parts = parts + 1
                assert(b.from == clock and (x - parent.x) ^ 2 + (y - parent.y) ^ 2 < 1e-6)
                assert((x - b.px) ^ 2 + (y - b.py) ^ 2 < 1e-6)
            end
        end
        assert(parts > 0, name .. kind)
        local Shots = require("music_run.shots")
        for _, dt in ipairs({ -0.2, 0.2 }) do
            local f = M.shape(c, e, cue.turn + dt, true)
            for _, b in ipairs(f.shots) do
                local alive = f.clock < b.out and f.clock >= (b.from or 0)
                assert(alive == Shots.live(f, b) and not (alive and dt < 0 and b.from == clock))
                assert(not alive or M.danger(e.kind, f, b.x + b.dx * f.distance, b.y + b.dy * f.distance, 4))
            end
        end
    end
end
c.plan.route = real
-- A song signs with its own pattern. It is read from the sound alone, starts
-- plain, and no family is ever cut to show the way.
do
    local Signature = require("music_run.signature")
    local s, again = c.plan.signature, M.compile(classic(J.decode(raw))).plan.signature
    assert(s.name == again.name and table.concat(s.contour, " ") == table.concat(again.contour, " "))
    assert(s.arms >= 3 and s.arms <= 8 and #s.spokes >= 5 and #s.spokes <= 10 and s.family ~= s.second)
    local z = { vocals = 0.2, other = 0.3, drums = 0.15, bass = 0.25, hat = 0.04 }
    for layer, family in pairs({ vocals = "flower", other = "spiral", drums = "wheel", bass = "wave", hat = "weave" }) do
        local old = z[layer]
        z[layer] = 3 * old
        assert(Signature.families(z)[1].name == family)
        z[layer] = old
    end
    local first, shapes = nil, {}
    for _, cue in ipairs(plan.events) do
        first = first or cue.layers and cue
    end
    assert(first and first.debut and not first.twist and #first.layers <= 4)
    local g, family = M.new(c, plan.start, c.duration), s.family
    for name in pairs(Signature.sprite) do
        s.family = name
        local list = Attacks.make(g, first, M.value)
        shapes[name] = #list[1].shots
        for k in ipairs(first.layers) do
            local e = list[k]
            assert(e.kind == "signature" and e.time == first.layers[k] and #e.shots >= 8, name)
        end
    end
    s.family = family
end
-- Special scenes: gates in the drop, cover from the speaker and a light in the
-- dark. Each keeps the route safe, is announced and never takes the climax.
do
    local Orchestra = require("music_run.orchestra")
    local pick, seen = Orchestra.kinds, { rush = 0, cover = 0, spot = 0 }
    for kind in pairs(seen) do
        Orchestra.kinds = function()
            return { kind }
        end
        local s = M.compile(classic(J.decode(raw)))
        local list = s.plan
        local g = M.new(s, list.start, s.duration)
        for _, scene in ipairs(list.scenes) do
            assert(not scene.special or scene ~= list.climax and scene.index > 1 and scene.index < #list.scenes and not scene.guest)
        end
        for _, cue in ipairs(list.events) do
            if cue.arrive then
                local e, near = Attacks.make(g, cue, M.value)[1], math.huge
                local x, y = Route.at(list.route, cue.arrive)
                assert(math.abs(M.shape(s, e, cue.arrive).x - x) < 1 and cue.arrive < cue.scene.clear)
                assert(e.gate.top < y - 60 and e.gate.low > y + 60 and cue.arrive - cue.time >= 1.3)
                for _, t in ipairs(list.steps) do
                    near = math.min(near, math.abs(t - cue.arrive))
                end
                assert(near < 0.05)
                seen.rush = seen.rush + 1
            elseif cue.machine == "cover" or cue.machine == "spot" then
                local e, hurt = Attacks.make(g, cue, M.value)[1], false
                assert(cue.time - cue.warningTime >= 1.15 and cue.time < cue.scene.clear)
                for t = e.time, e.stop, 1 / 120 do
                    local h, x, y = M.shape(s, e, t, true), Route.at(list.route, t)
                    assert(not M.danger(e.kind, h, x, y, 11), kind)
                    hurt = hurt or M.danger(e.kind, h, 90, 90, 11) and M.danger(e.kind, h, 1190, 90, 11)
                end
                assert(hurt, kind)
                seen[kind] = seen[kind] + 1
            end
        end
    end
    Orchestra.kinds = pick
    for kind, n in pairs(seen) do
        assert(n >= 2, kind .. n)
    end
end
-- Living enemies: limited turns, one path at a time and the same run at any frame rate.
do
    local Minions = require("music_run.minions")
    local ends = {}
    for _, guest in ipairs({ "homing", "swarm", "tweeter" }) do
        for _, fps in ipairs({ 60, 144 }) do
            local g = M.new(c, plan.start, c.duration)
            g.memory.events, g.immune = {}, 1000
            g.player.x, g.player.y = 1100, 560
            M.update(g, plan.start + 4, 0, 0)
            local scene = { index = 1, time = 0, clear = plan.start + 20, stop = plan.start + 21, machine = "turntable" }
            scene.guest, scene.minions = guest, guest == "tweeter" and 1 or 0
            local real = c.plan.scenes
            c.plan.scenes = { scene }
            local at = c.plan.beats[1]
            for _, t in ipairs(c.plan.beats) do
                at = at < g.time + 1 and t or at
            end
            local cue = { machine = "turntable", scene = scene, phase = plan.parts[1], star = 5, minion = 1 }
            cue.time, cue.warningTime, cue.burst = at, at - 0.9, at + 3
            local e = Minions.fire(g, cue, M.value)
            assert(e and e.support)
            g.active[#g.active + 1] = e
            local from, turned, burst = g.time, 0, nil
            for i = 1, 5 * fps do
                M.update(g, from + i / fps, 0, 0)
                for _, x in ipairs(g.active) do
                    burst = burst or x.kind == "burst" and x
                end
                if guest == "swarm" and g.time < e.stop then
                    for _, b in ipairs(e.swarm) do
                        assert(b.x >= 78 and b.x <= 1202 and b.vx ^ 2 + b.vy ^ 2 < 301 ^ 2)
                    end
                end
            end
            if guest == "homing" then
                for _, b in ipairs(e.shots) do
                    turned = turned + (b.from and 1 or 0)
                    for _, o in ipairs(e.shots) do
                        if o ~= b and o.px and math.abs(o.from - b.out) < 1e-9 then
                            local ox, oy = b.x + b.dx * b.speed * (b.out - M.value(c, "flowClock", e.time)), nil
                            if math.abs(ox - o.px) < 1e-6 then
                                assert(b.dx * o.dx + b.dy * o.dy >= math.cos(e.homing.limit) - 1e-6)
                            end
                        end
                    end
                end
                assert(turned >= 4, "turns " .. turned .. " left " .. e.homing.turns .. " heads " .. #e.heads)
            elseif guest == "swarm" then
                assert(burst and burst.time == cue.burst and e.center)
            end
            local mark = guest == "swarm" and e.swarm[1].x or guest == "homing" and e.shots[#e.shots].px or g.posts[1].y
            assert(not ends[guest] or math.abs(ends[guest] - mark) < 6, guest)
            ends[guest] = mark
            c.plan.scenes = real
        end
    end
end
-- Traps: a hunter blows up the enemy next to the player, the same at any frame rate.
-- Grazed shots hit the machine on a beat. Damage survives a retry and breaks it.
do
    local Power, seen = require("music_run.power"), nil
    local real = c.plan.scenes
    for _, fps in ipairs({ 60, 144 }) do
        local g = M.new(c, plan.start, c.duration)
        g.memory.events, g.immune = {}, 1000
        local scene = { index = 1, time = 0, clear = plan.start + 20, stop = plan.start + 21, machine = "turntable" }
        scene.guest, scene.minions = "homing", 1
        c.plan.scenes = { scene }
        g.player.x, g.player.y = 1150, 300
        M.update(g, plan.start + 4, 0, 0)
        local at = g.time + 1
        local cue = { machine = "turntable", scene = scene, phase = plan.parts[1], star = 3 }
        cue.time, cue.warningTime = at, at - 0.9
        g.active = { require("music_run.minions").fire(g, cue, M.value) }
        local from, points = g.time, g.score.points
        for i = 1, 6 * fps do
            local u = g.posts[1]
            local dx, dy = u.x - g.player.x, u.y - g.player.y
            M.update(g, from + i / fps, math.abs(dx) > 8 and dx or 0, math.abs(dy) > 8 and dy or 0)
        end
        assert(g.traps == 1 and g.posts[1].down and g.score.points >= points + 500 and g.memory.scenes[1].trap)
        assert(not seen or math.abs(seen - g.trapped.time) < 0.1)
        seen = g.trapped.time
    end
    c.plan.scenes = real
    local finale, tough = c.plan.finale, c.plan.toughness
    assert(finale > c.plan.last.time and finale <= c.plan.last.stop and tough >= 4)
    for _, strong in ipairs({ true, false }) do
        local g = M.new(c, plan.start, c.duration)
        g.memory.events = {}
        local sent = 0
        for t = plan.start, finale + 0.2, 0.05 do
            if sent < (strong and tough or tough - 1) and t > plan.start + 1 and t < finale - 2 then
                -- Three rows of one shot: the grazed one leaves, the others fly on.
                sent = sent + 1
                local e = { shots = {} }
                for i = 1, 3 do
                    e.shots[i] = { x = 100 * i, y = 300, dx = 1, dy = 0, out = 1e9 }
                end
                if Power.open(g, g.time) or Power.open(g, g.time + 1.5) then
                    sent = sent - 1
                else
                    Power.answer(g, e, e.shots[2], { clock = 5, distance = 10 })
                    local x = g.returns[#g.returns]
                    assert(e.shots[2].gone and e.shots[2].out == 5 and not e.shots[1].gone and x.x == 210)
                    local on = 0
                    for _, beat in ipairs(c.plan.beats) do
                        on = on + ((beat == x.go or beat == x.land) and 1 or 0)
                    end
                    assert(on == 2 and x.go > g.time and x.land > x.go)
                end
            end
            M.update(g, t, 0, 0)
        end
        local n = Power.cracks(g)
        assert(#g.returns == 0 and n == sent, n .. " " .. sent)
        assert((g.broken ~= nil) == strong and g.hp == 6)
        assert(Power.cracks(M.new(c, c.plan.last.time, c.duration, false, g.memory)) == Power.cracks(g))
    end
end
-- A hit clears the shots around the ship, but not the rest of the room.
do
    local Power, Shots = require("music_run.power"), require("music_run.shots")
    local g = M.new(c, plan.start, c.duration)
    local e = { time = 0, shots = { { x = 700, y = 360, out = 9 }, { x = 1100, y = 360, out = 9 } } }
    e.shots[1].dx, e.shots[1].dy, e.shots[2].dx, e.shots[2].dy = 0, 0, 0, 0
    g.active = { e }
    assert(not Power.absorb(g, function()
        return { shots = e.shots, distance = 0, clock = 5 }
    end))
    assert(e.shots[1].gone and not e.shots[2].gone and Shots.live({ clock = 5 }, e.shots[2]))
end
-- The stage never borrows a color that means danger, warning or help.
do
    local Palette, Report = require("music_run.palette"), require("music_run.report")
    for v = 0, 0.6, 0.1 do
        for o = 0, 0.6, 0.1 do
            local p = Palette.of({ profile = { vocals = v, other = o, drums = 0.2, bass = 0.25, hat = 0.04 } })
            for _, name in ipairs({ "line", "sun", "beam" }) do
                local red, green, blue = p[name][1], p[name][2], p[name][3]
                assert(red <= blue or green > red, name)
                assert(not (green > 0.9 and blue > 0.7 and red < 0.5), name)
            end
        end
    end
    local g = { memory = {}, time = 5, finish = 10, chart = { plan = { start = 0 } } }
    assert(Report.comment(g):find("Nothing"))
    for k = 6, 9 do
        g.time = k
        Report.mark(g, "hit", "strings")
    end
    assert(Report.comment(g):find("the Strings") and Report.comment(g):find("first half") and #g.memory.marks == 4)
end
-- A rescue takes nearby shots out of the world, including their later parts.
do
    local g = M.new(c, plan.start, c.duration)
    M.update(g, plan.start + 1, 0, 0)
    local x, y, now = g.player.x, g.player.y, g.time
    local shot = { x = x, y = y, dx = 1, dy = 0, speed = 1, from = 0, out = 1e9 }
    local later = { x = x, y = y, dx = 0, dy = 1, speed = 1, from = 1e8, out = 1e9, parent = shot }
    local far = { x = x - 400, y = y, dx = 1, dy = 0, speed = 1, from = 0, out = 1e9 }
    local e = { machine = "turntable", kind = "groove", barrage = true, motion = "Pulse", grazed = {}, scene = plan.scenes[1] }
    e.time, e.impactTime, e.stop, e.shots = now, now, now + 5, { shot, later, far }
    g.active, g.memory.events = { e }, {}
    g.score.flow = 100
    M.update(g, now + 0.05, 0, 0)
    assert(g.rescues == 1 and g.hp == 6 and shot.gone and later.gone and not far.gone and g.score.flow < 100)
end
-- A gap in the music stops the world without hurting anyone, then it goes on.
do
    local g = M.new(c, plan.start, c.duration)
    M.update(g, plan.start + 1, 0, 0)
    g.memory.events, g.active = {}, {}
    local hush, clock, now = c.features.hush, c.features.flowClock, g.time
    local mask, still, k = {}, {}, math.floor(now * c.fps) + 2
    for i = 1, #clock do
        mask[i] = i >= k and i < k + 12 and 1 or 0
        still[i] = i < k and clock[i] or i < k + 12 and clock[k] or clock[i] - clock[k + 12] + clock[k]
    end
    c.features.hush, c.features.flowClock = mask, still
    local e = { machine = "turntable", kind = "groove", barrage = true, motion = "Pulse", grazed = {}, scene = plan.scenes[1] }
    e.time, e.impactTime, e.stop = now, now, now + 5
    e.shots = { { x = g.player.x, y = g.player.y, dx = 1, dy = 0, speed = 0.01, out = 1e9 } }
    g.immune = (k + 1) / c.fps
    g.active = { e }
    M.update(g, (k + 9) / c.fps, 0, 0)
    assert(g.frozen and g.memory.hits == 0 and g.active[1] == e)
    M.update(g, (k + 16) / c.fps, 0, 0)
    assert(not g.frozen and g.memory.hits == 1)
    c.features.hush, c.features.flowClock = hush, clock
end
-- Walls push but never reach the route, and the voice pays only those near it.
do
    local Ribbon = require("music_run.ribbon")
    local heard
    for t = plan.start, plan.finish, 0.05 do
        local w = M.value(c, "walls", t)
        local x, y = Route.at(plan.route, t)
        assert(w >= 0 and w <= 60 and x > 80 + w and x < 1200 - w and y > 82 + w and y < 638 - w)
        local rx, ry, alpha = Ribbon.at(c, t, M.value)
        assert(alpha == 0 or rx > 130 and rx < 1150 and ry > 140 and ry < 580)
        heard = heard or alpha > 0.9 and { t, rx, ry }
    end
    if heard then
        for _, off in ipairs({ 0, 300 }) do
            local g = { chart = c, time = heard[1], player = { x = heard[2] + off, y = heard[3] }, score = { flow = 0, points = 0, mult = 1 } }
            Ribbon.update(g, 0.1, M.value)
            assert((g.score.flow > 0) == (off == 0))
        end
    end
end
-- An independent search agrees that a real scene can be crossed.
do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    for k = 1, 600 do
        M.update(g, plan.start + k / 60, 0, 0)
        O.plan(g, M, M.value)
    end
    assert(g.lane and #g.lane == 29 and g.stats.noLane == 0)
end
print("PASS: scenes, calls, machine geometry, rests and planned route")
-- Forecast rays and rendered bodies must agree, including after a turn.
for _, motion in ipairs({ "Hunter", "Pulse", "Drift", "Split", "Curve", "Boomerang", "Freeze" }) do
    q.motion = motion
    local attack = B.make(a, q, "helix", 3, 0.8, M.value, 12)
    assert(I.lock(a, attack, q))
    for _, dt in ipairs({ 0.1, 0.9, 1.3, 1.8 }) do
        local h = M.shape(c, attack, q.launchTime + dt)
        local fast = M.shape(c, attack, q.launchTime + dt, true)
        for j, pt in ipairs(h.shots) do
            local ray = fast.shots[j]
            assert(pt.speed <= (motion == "Hunter" and 350 or 250))
            if motion == "Freeze" and dt < 0.9 then
                assert(h.waiting and not M.danger(attack.kind, h, pt.x, pt.y, 4))
                assert(not M.danger(attack.kind, fast, pt.x, pt.y, 4))
            end
            assert(math.abs(pt.x - ray.x - ray.dx * fast.distance) < 1e-5)
            assert(math.abs(pt.y - ray.y - ray.dy * fast.distance) < 1e-5)
        end
    end
end
local score = require("music_run.score")
a.time = plan.beats[2]
score.graze(a)
assert(a.score.rhythm == 1 and a.score.points == 60)
local vsync = 1
local now = 0
love = {
    window = {
        getVSync = function()
            return vsync
        end,
        setVSync = function(v)
            vsync = v
        end,
    },
    system = {
        getOS = function()
            return "OS X"
        end,
    },
    timer = {
        getTime = function()
            return now
        end,
        sleep = function(d)
            now = now + d
        end,
    },
}
local pacing = require("music_run.pacing")
for _ = 1, 30 do
    now = now + 1 / 30
    pacing.frame(true)
end
assert(vsync == 0)
pacing.frame(false)
assert(vsync == 1)
print("PASS: seven trajectories, rhythm bonus and macOS frame pacing")
