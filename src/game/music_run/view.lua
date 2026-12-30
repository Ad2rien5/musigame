local balance = require("music_run.balance")
local g = love.graphics
local menu = require("front.menu")
local label = menu.label
local sim = require("music_run.runtime")
local mint = { 0.3, 1, 0.84 }
local violet = { 0.65, 0.53, 1 }
local gold = { 1, 0.76, 0.26 }
local pink = { 1, 0.19, 0.4 }
local dim = { 0.63, 0.69, 0.83 }
local colors = { pink, violet, mint, gold }
local layers = { "drums", "bass", "vocals", "other" }
local Stage = require("music_run.stage")
local Orchestra = require("music_run.orchestra")
local BarrageView = require("music_run.barrage_view")
local MachineView = require("music_run.machine_view")
local Glow = require("front.glow")
local Sparks = require("front.sparks")
local tips = {
    spiral = "Follow the turning gaps",
    rings = "Find the break",
    helix = "Weave between strands",
    needle = "Sidestep the amber line",
    crystal = "Slip between columns",
    nova = "Find the widest gap",
    butterfly = "Follow the curling wings",
    mine = "Leave the star before it bursts",
    side = "Watch both flanks",
    hunter = "Sidestep the charge",
    echo = "Leave your trail",
    intercept = "Break your heading",
    orbit = "Escape the spiral",
    swarm = "Slip past the flock",
    sentinel = "Read the fan",
    fan = "Slip between rays",
    pulse = "Find a lane",
    cross = "Watch both edges",
    predict = "Change direction",
    gate = "Find the opening",
    ring = "Exit through the break",
    tiles = "Leave the marked tiles",
    flow = "Follow the melody",
    beam = "Step clear of the sweep",
}

local function card(x, y, w, h)
    g.setColor(0.075, 0.085, 0.16)
    g.rectangle("fill", x, y, w, h, 10)
end
local function selection(_, r)
    -- Prepare every picture now, so the first bar never stutters.
    MachineView.warm()
    Glow.warm()
    if r.mode == "design" then
        -- The AI at work: what it hears and how far it is.
        local tried = r.tried or 0
        label(36, "Designing the attacks of this song", 0, 257, mint, 1280)
        label(
            19,
            r.heard == "balance" and "It fits the song to all three modes"
                or r.heard and "It hears " .. r.heard
                or "It listens to the song",
            0,
            317,
            dim,
            1280
        )
        card(260, 363, 760, 8)
        g.setColor(mint)
        g.rectangle("fill", 260, 363, 760 * math.min(1, tried / 240), 8)
        label(16, "Simulated players tried " .. tried .. " attacks", 0, 388, dim, 1280)
        label(16, "Enter   Start now with known machines        Esc   Menu", 0, 440, dim, 1280)
        return
    end
    label(36, "Preparing your run", 0, 257, mint, 1280)
    label(
        19,
        r.mode == "busy" and "Waiting for analysis" or "Separating audio   /   " .. r.progress .. "%",
        0,
        317,
        dim,
        1280
    )
    card(260, 363, 760, 8)
    g.setColor(mint)
    g.rectangle("fill", 260, 363, 7.6 * r.progress, 8)
    label(16, "Starting shortly with available analysis        Esc   Menu", 0, 420, dim, 1280)
end

local function hazard(a, e)
    local pre = a.time < e.time
    local h = sim.shape(a.chart, e, e.held or math.max(e.time, a.time))
    local c = e.held and dim or pre and gold or pink
    local function tint(alpha)
        g.setColor(c[1], c[2], c[3], alpha)
    end
    local function bar(x, y, w, height)
        tint(pre and 0.13 or 0.46)
        g.rectangle("fill", x, y, w, height)
        tint(1)
        g.rectangle("line", x, y, w, height)
    end
    g.setLineWidth(2)
    if e.barrage then
        return BarrageView.draw(a, e, h, pre, c)
    end
    if pre and e.emitter then
        local u = e.emitter
        local radius = 10 + 12 * math.min(1, (e.time - a.time) / balance.warning)
        tint(0.6)
        g.circle("line", u.x, u.y, radius)
        Stage.enemy("sentinel", u.x, u.y, 1, 0, c)
    end
    if e.shots then
        if pre and e.actor then
            local prev = h
            for i = 1, 30 do
                local nextFrame = sim.shape(a.chart, e, e.time + e.life * i / 30)
                tint(0.48)
                for k, pt in ipairs(nextFrame.shots) do
                    local last = prev.shots[k]
                    if i % 2 == 1 then
                        g.line(last.x, last.y, pt.x, pt.y)
                    end
                end
                prev = nextFrame
            end
        end
        for _, b in ipairs(e.shots) do
            local x, y = b.x + b.dx * h.distance, b.y + b.dy * h.distance
            if e.actor then
                Stage.enemy(e.kind, x, y, b.dx, b.dy, c)
            elseif pre then
                tint(0.24)
                g.line(x, y, x + b.dx * 1350, y + b.dy * 1350)
                tint(0.95)
                g.line(x, y, x + b.dx * 58, y + b.dy * 58)
            else
                tint(0.55)
                g.line(x, y, x - b.dx * 24, y - b.dy * 24)
            end
            tint(0.2)
            g.circle("fill", x, y, 12)
            tint(1)
            g.circle("fill", x, y, 7)
            g.setColor(1, 0.95, 0.9)
            g.circle("fill", x, y, 3)
        end
    elseif e.kind == "gate" or e.kind == "flow" then
        local x, w = h.x and h.x - 14 or 64, h.x and 28 or 1152
        if e.kind == "flow" and pre then
            h = sim.shape(a.chart, e, e.time + 0.92)
        end
        if h.y - h.gap > 72 then
            bar(x, 72, w, h.y - h.gap - 72)
        end
        if h.y + h.gap < 648 then
            bar(x, h.y + h.gap, w, 648 - h.y - h.gap)
        end
        g.setColor(mint)
        for _, side in ipairs({ -1, 1 }) do
            local y = h.y + side * h.gap
            g.line(x - 6, y, x + w + 6, y)
        end
        local cx = h.x or a.player.x
        local cy = h.y
        if math.abs(cy - a.player.y) > h.gap - 12 then
            local d = cy > a.player.y and 1 or -1
            g.polygon("fill", cx - 9, cy - 7 * d, cx + 9, cy - 7 * d, cx, cy + 6 * d)
        end
        if h.x then
            local dir = e.flip and 1 or -1
            label(24, e.flip and ">>" or "<<", h.x + dir * 56 - 30, h.y - 14, mint, 60)
        end
    elseif e.kind == "ring" then
        local radius = pre and 276 or h.r
        if pre then
            -- Mark where the moving exit will be when it reaches the player.
            local p = a.player
            local distance = math.sqrt((p.x - 640) ^ 2 + (p.y - 360) ^ 2)
            local target = e.angle + e.spin * (1 - math.min(1, distance / 740))
            g.setColor(mint)
            for i = 1, 5 do
                local r = 100 + 18 * i
                g.circle("fill", 640 + math.cos(target) * r, 360 + math.sin(target) * r, 2 + i * 0.45)
            end
        end
        tint(pre and 0.6 or 1)
        g.setLineWidth(pre and 3 or 24)
        g.arc("line", "open", 640, 360, radius, h.angle + h.arc, h.angle + 2 * math.pi - h.arc, 128)
        g.setColor(mint)
        for _, angle in ipairs({ h.angle + h.arc, h.angle - h.arc }) do
            g.circle("fill", 640 + radius * math.cos(angle), 360 + radius * math.sin(angle), 7)
        end
    elseif e.kind == "beam" then
        local function line(angle, w)
            g.setLineWidth(w)
            local x, y = 700 * math.cos(angle), 700 * math.sin(angle)
            g.line(640 - x, 360 - y, 640 + x, 360 + y)
        end
        tint(0.14)
        for i = 1, 7 do
            line(h.angle + e.spin * i / 20, 2)
        end
        tint(1)
        line(h.angle, pre and 3 or 18)
    else
        for x = 64, 1072, 144 do
            for y = 72, 504, 144 do
                if sim.danger("tiles", h, x + 72, y + 72, 0) then
                    bar(x + 1, y + 1, 142, 142)
                    if pre then
                        local extent = 65 * math.min(1, (e.time - a.time) / balance.warning)
                        g.rectangle("line", x + 72 - extent, y + 72 - extent, 2 * extent, 2 * extent)
                    end
                end
            end
        end
    end
    g.setLineWidth(1)
end

--- The camera answers strong moments. It follows song time, so pausing holds it.
local function jolt(s, a)
    if not (s.effects and s.shake and a.chart.plan and a.chart.plan.scenes) then
        return 0, 0, 0
    end
    local t, x, y, punch = a.time, 0, 0, 0
    local function kick(at, long, size, zoom)
        local u = at and (t - at) / long or 1
        if u >= 0 and u < 1 then
            local w = (1 - u) ^ 2
            x, y = x + size * w * math.sin(71 * (t - at)), y + size * w * math.cos(57 * (t - at))
            punch = punch + zoom * w
        end
    end
    kick(s.run.hit, 0.35, 13, 0.012)
    kick(a.rescued and a.rescued.time, 0.3, 6, 0.02)
    kick(a.broken, 0.8, 18, 0.05)
    local scene = require("music_run.orchestra").scene(a.chart.plan, t)
    if scene and scene.special == "rush" then
        kick(scene.time, 0.6, 5, 0.04)
    end
    return x, y, punch
end

local function field(s, a)
    local r = s.run
    local t, p = a.time, a.player
    -- Expand the playfield without scaling HUD typography or collision units.
    g.push("all")
    -- Every kick punches the camera a little. Hits and controls stay unscaled.
    local kick = s.effects and a.chart.features.heat and sim.value(a.chart, "kick", t) or 0
    kick = kick * (1 - 0.6 * (a.crowd and a.crowd.level or 0))
    local zoom = 1.052
    local jx, jy, punch = jolt(s, a)
    g.translate(640 + jx, 360 + jy)
    g.scale(zoom * (1 + 0.014 * kick + punch))
    g.translate(-640, -360)
    Stage.background(a, s.effects)
    local sx, sy, sc = require("front.screen").transform()
    g.intersectScissor(
        sx + (640 - 576 * zoom) * sc,
        sy + (360 - 288 * zoom) * sc,
        1152 * zoom * sc,
        576 * zoom * sc
    )
    local scenes = a.chart.plan and a.chart.plan.scenes
    if scenes then
        MachineView.scene(a)
    elseif a.chart.barrage then
        BarrageView.boss(a)
    end
    if a.scout and a.scout.item == a.memory.events[a.index] then
        local u = a.scout
        Stage.enemy("hunter", u.x, u.y, p.x - u.x, p.y - u.y, violet)
    end
    for _, e in ipairs(a.active) do
        if not e.machine then
            hazard(a, e)
        end
    end
    if r.hit and t - r.hit < 0.38 then
        local u = (t - r.hit) / 0.38
        if scenes then
            g.setColor(1, 0.1, 0.25, 0.3 * (1 - u))
            g.rectangle("fill", 64, 72, 1152, 576)
        end
        g.setColor(1, 0.35, 0.4, 1 - u)
        g.setLineWidth(4)
        g.rectangle("line", 67, 75, 1146, 570, 8)
        g.circle("line", p.x, p.y, 16 + 58 * u)
        g.setLineWidth(1)
        label(16, "-1", p.x - 24, p.y - 36 - u * 32, pink, 48)
    end
    if scenes then
        MachineView.power(a)
        if s.effects then
            Sparks.draw(a, r.hit)
        end
    end
    if r.guide and r.mode == "play" then
        -- Only the tutorial points at the way to dance.
        local dx, dy = require("music_run.guide").arrow(r)
        for i = 0, dx and 2 or -1 do
            local x, y = p.x + dx * (62 + 22 * i), p.y + dy * (62 + 22 * i)
            g.setColor(mint[1], mint[2], mint[3], 0.9 - 0.25 * i)
            g.setLineWidth(5)
            g.line(
                x - 9 * dx - 13 * dy,
                y - 9 * dy + 13 * dx,
                x + 5 * dx,
                y + 5 * dy,
                x - 9 * dx + 13 * dy,
                y - 9 * dy - 13 * dx
            )
        end
        g.setLineWidth(1)
    end
    Stage.ship(a, s.effects, r.hit)
    if a.spark and t - a.spark < 0.38 then
        if s.effects then
            local u = (t - a.spark) / 0.38
            g.setColor(0.32, 1, 0.85, 1 - u)
            for j = 1, 6 do
                local angle = j * math.pi / 3 + u
                g.circle(
                    "fill",
                    p.x + (12 + 24 * u) * math.cos(angle),
                    p.y + (12 + 24 * u) * math.sin(angle),
                    2
                )
            end
        end
        if not scenes then
            label(14, a.perfect == a.spark and "ON BEAT" or "GRAZE", p.x - 45, p.y - 38, mint, 90)
        end
    end
    g.pop()
end

--- The song as one thin line on the ceiling of the arena.
local function thread(a, start)
    local width, t = 1152 * 1.052, a.time
    local x0 = 640 - width / 2
    for _, x in ipairs(a.chart.plan.scenes) do
        local from = x0 + width * math.max(0, x.time - start) / (a.finish - start)
        local to = x0 + width * math.min(1, (x.stop - start) / (a.finish - start)) - 3
        g.setColor(0.75, 0.78, 1, 0.16)
        g.rectangle("fill", from, 51, math.max(1, to - from), 3)
        if t > x.time then
            local u = math.min(1, (t - x.time) / (x.stop - x.time))
            local note = a.memory.scenes and a.memory.scenes[x.index]
            local tone = u >= 1 and note and note.clean and mint or { 0.75, 0.78, 1 }
            g.setColor(tone[1], tone[2], tone[3], 0.9)
            g.rectangle("fill", from, 51, math.max(1, (to - from) * u), 3)
        end
    end
end

--- The lesson of the tutorial below the arena: what to do and how far it is.
local function lesson(r, pulse)
    local Guide = require("music_run.guide")
    local l, n, goal = Guide.lessons[r.lesson], Guide.progress(r)
    g.setColor(0.024, 0.024, 0.079, 0.94)
    g.rectangle("fill", 0, 664, 1280, 56)
    label(24, l.title, 34, 671, mint)
    label(14, string.format("Lesson %d of %d", r.lesson, #Guide.lessons), 34, 699, dim)
    label(19, Guide.text(r), 260, 671, r.passed and mint or nil, 760)
    -- One mark for every step of the goal.
    local x = 640 - 11 * (goal - 1)
    for i = 1, goal do
        g.setColor(mint[1], mint[2], mint[3], i <= n and 0.75 + 0.25 * pulse or 0.2)
        g.rectangle("fill", x + 22 * (i - 1) - 8, 704, 16, 5, 2)
    end
    label(14, "Enter   Skip", 1040, 674, dim, 206, "right")
    label(14, "R   Again      Esc   Menu", 1040, 697, dim, 206, "right")
end

--- The whole run on one map: how hot the song was and what happened where.
local function result(_, r, a)
    local m, score, plan = a.memory, a.score, a.chart.plan
    g.setColor(0.02, 0.02, 0.06, 0.62)
    g.rectangle("fill", 0, 0, 1280, 720)
    card(170, 104, 940, 500)
    local title = ({ won = a.broken and "MACHINE BROKEN" or "SONG SURVIVED", lost = "THE MACHINE WINS" })[r.mode]
    if r.mode == "lost" then
        title = string.format(
            "%s  AT %d%%",
            title,
            math.floor(100 * (a.time - plan.start) / (a.finish - plan.start))
        )
    end
    label(36, title, 170, 130, r.mode == "won" and mint or pink, 940)
    label(52, string.format("%d", math.floor(score.points)), 170, 176, nil, 940)
    local rank, stars = require("music_run.score").rank(a)
    local best = score.points >= r.best and score.points > 0 and "New best" or "Best  " .. math.floor(r.best)
    label(
        19,
        (r.mode == "won" and "Rank " .. rank .. "  " .. string.rep("*", stars) .. "      " or "") .. best,
        170,
        246,
        gold,
        940
    )
    local left, wide, floor, high = 214, 852, 424, 96
    local function at(t)
        return left + wide * math.max(0, math.min(1, (t - plan.start) / (a.finish - plan.start)))
    end
    for i = 0, 141 do
        local t = plan.start + (a.finish - plan.start) * i / 142
        local h = 8 + (high - 8) * sim.value(a.chart, "heat", t)
        local seen = t <= a.time
        local scene = require("music_run.orchestra").scene(plan, t)
        local note = scene and m.scenes and m.scenes[scene.index]
        -- A pattern survived without a hit stays green.
        local tone = note and note.clean and mint or { 0.62, 0.53, 1 }
        g.setColor(tone[1], tone[2], tone[3], seen and 0.35 + 0.5 * h / high or 0.13)
        g.rectangle("fill", at(t), floor - h, wide / 142 - 1.5, h)
    end
    local marks = { hit = pink, rescue = mint, ["break"] = { 1, 1, 1 }, blast = gold, blow = mint }
    for _, x in ipairs(m.marks or {}) do
        local y = floor - high - 12
        g.setColor(marks[x.kind])
        g.setLineWidth(2)
        g.line(at(x.time), y + 8, at(x.time), floor)
        if x.kind == "hit" then
            g.circle("fill", at(x.time), y, 7)
        elseif x.kind == "rescue" then
            g.circle("line", at(x.time), y, 7)
        else
            g.polygon("fill", at(x.time), y - 9, at(x.time) + 9, y, at(x.time), y + 9, at(x.time) - 9, y)
        end
    end
    local Power = require("music_run.power")
    local n, need = Power.cracks(a)
    local clean, all = Power.clean(a)
    local list = {
        { "Clean patterns", clean .. " / " .. all, mint },
        { "Your best", math.max(r.cleanBest or 0, clean) .. " / " .. all, gold },
        { "In step", math.floor(100 * require("music_run.dance").share(a) + 0.5) .. "%", { 0.62, 0.7, 1 } },
        { "Machine damage", math.floor(100 * math.min(1, n / need)) .. "%", { 1, 1, 1 } },
        { "Close shots", score.grazes, mint },
        { "Hits", m.hits, pink },
    }
    for i, x in ipairs(list) do
        local px = 190 + (i - 1) * 150
        label(24, tostring(x[2]), px, 446, x[3], 150)
        label(14, x[1], px, 478, dim, 150)
    end
    label(19, require("music_run.report").comment(a), 190, 506, { 0.78, 0.7, 1 }, 900)
    local told = { require("music_run.mind").story(a) }
    for _, x in ipairs(require("music_run.coach").story(a)) do
        told[#told + 1] = #told < 2 and x.text or nil
    end
    if #told > 0 then
        label(14, "WHAT THE AI DID      " .. table.concat(told, "      "), 190, 539, dim, 900)
    end
    local keys = r.mode == "lost"
            and #m.checkpoints > 1
            and "Enter   Checkpoint      R   Restart      Esc   Menu"
        or "R   Play again      Esc   Menu"
    label(16, keys .. (r.unsaved and "      Score not saved" or ""), 170, 571, dim, 940)
end

return function(s)
    local r = s.run
    g.push("all")
    g.clear(0.025, 0.034, 0.078)
    if not r.arena then
        selection(s, r)
        g.pop()
        return
    end
    local a = r.arena
    local t, p = a.time, a.player
    -- Bloom stays inside the playfield. Text and lives are drawn crisp on top.
    local crowd = MachineView.crowd(a)
    Glow.draw(s.effects, (0.55 + 0.25 * sim.value(a.chart, "pulse", t)) * (1 - 0.45 * crowd), function()
        field(s, a)
    end)
    local scenes = a.chart.plan and a.chart.plan.scenes
    if not scenes then
        g.setColor(0.024, 0.024, 0.079, 0.94)
        g.rectangle("fill", 0, 0, 1280, 56)
        g.rectangle("fill", 0, 664, 1280, 56)
    end
    local m, score = a.memory, a.score
    local part = m.parts[m.index]
    -- Lives. A lost one flashes, and the last one beats with the song.
    local pulse = sim.value(a.chart, "pulse", t)
    if scenes then
        -- The gauge of the ring once more, for a look from the side.
        local full = score.flow >= 100
        g.setColor(0.3, 0.34, 0.5, 0.5)
        g.rectangle("fill", 34, 43, 186, 4, 2)
        g.setColor(mint[1], mint[2], mint[3], full and 0.7 + 0.3 * pulse or 0.75)
        g.rectangle("fill", 34, 43, 1.86 * score.flow, 4, 2)
        if full or score.guard then
            label(14, full and "FULL POWER" or "SHIELD", 230, 34, mint)
        end
    end
    for i = 1, a.chart.plan and balance.lives or 5 do
        local x, full = 34 + (i - 1) * 32, i <= a.hp
        local shape = { x + 8, 18, x + 28, 18, x + 20, 38, x, 38 }
        local lost = i == a.hp + 1 and r.hit and math.max(0, 1 - (t - r.hit) / 0.6) or 0
        if full then
            g.setColor(a.hp == 1 and pink or mint)
            g.polygon("fill", shape)
        else
            g.setColor(1, 0.3 + 0.2 * lost, 0.45, 0.22 + 0.78 * lost)
            g.setLineWidth(2)
            g.polygon(lost > 0 and "fill" or "line", shape)
        end
    end
    if a.hp == 1 and not scenes then
        g.setColor(pink[1], pink[2], pink[3], 0.7 * pulse)
        g.setLineWidth(2 + 3 * pulse)
        g.polygon("line", 45, 14, 73, 14, 63, 42, 35, 42)
    end
    -- The song. Each block is one scene, lit up as it is survived.
    local function progress(at)
        return 390 + 500 * (at - r.start) / (a.finish - r.start)
    end
    if scenes and not r.guide then
        thread(a, r.start)
    end
    local blocks = scenes and {} or m.parts
    for i, x in ipairs(blocks) do
        local from, to = progress(x.time) + 2, progress(math.min(a.finish, x.stop or a.finish)) - 2
        if i == 1 then
            from = 390
        end
        g.setColor(0.2, 0.22, 0.38)
        -- Taller blocks are hotter scenes, so the arc of the level is visible.
        local tall = x.heat and 4 + 16 * x.heat or 8
        g.rectangle("fill", from, 34 - tall, math.max(1, to - from), tall, 2)
        local reached = math.min(to, progress(t))
        if reached > from then
            g.setColor(t < (x.stop or a.finish) and gold or mint)
            g.rectangle("fill", from, 34 - tall, reached - from, tall, 2)
        end
    end
    local boosted = score.bonus > t
    if scenes then
        label(
            24,
            string.format("%d", math.floor(score.points)),
            990,
            20,
            { 0.95, 0.97, 1, 0.85 },
            226,
            "right"
        )
    else
        label(
            36,
            string.format("%d", math.floor(score.points)),
            930,
            10,
            boosted and gold or { 0.95, 0.97, 1 },
            310,
            "right"
        )
    end
    local mult = score.mult * (boosted and 2 or 1)
    if mult > 1 then
        label(
            19,
            string.format("x%.1f", mult),
            scenes and 1224 or 906,
            scenes and 23 or 19,
            boosted and gold or mint,
            80,
            "left"
        )
    end
    local e = not scenes and a.active[#a.active]
    if scenes and r.mode == "play" then
        if r.f2 then
            MachineView.rhythm(a)
        end
        if not r.guide then
            MachineView.banner(a)
        end
    end
    label(
        16,
        a.silent and not scenes and "REST"
            or e and (e.kind:upper() .. "    /    " .. tips[e.kind])
            or scenes and ""
            or "Move with WASD or arrows",
        64,
        671,
        gold
    )
    label(
        14,
        scenes and (r.guide or t - r.start > 6) and ""
            or "Esc   Pause    /    R   Retry    /    4   Music",
        740,
        674,
        dim,
        475,
        "right"
    )
    local scene = scenes and Orchestra.scene(a.chart.plan, t)
    local pick = scene and a.coach and a.coach.picks[scene.index]
    if r.f1 and scene and a.coach then
        pick = pick or { choice = "", reason = "watching you" }
        -- The whole decision: the chance of a hit for every choice and the aim.
        local Coach = require("music_run.coach")
        local x, y = p.x < 480 and 836 or 80, 486
        card(x, y, 364, 142)
        label(14, "AI DIRECTOR   /   " .. a.director.style, x + 14, y + 10, violet, 336, "left")
        for i, choice in ipairs(Coach.choices) do
            local row, chance = y + 14 + 20 * i, pick.chances and pick.chances[choice]
            local color = choice == pick.choice and mint or dim
            label(14, choice, x + 14, row, color, 60, "left")
            if chance then
                g.setColor(color[1], color[2], color[3], 0.75)
                g.rectangle("fill", x + 78, row + 4, 210 * chance, 8)
                label(14, string.format("%.0f%%", 100 * chance), x + 296, row, color, 54, "right")
            end
        end
        if pick.target then
            g.setColor(1, 1, 1, 0.8)
            g.rectangle("fill", x + 77 + 210 * pick.target, y + 34, 2, 58)
        end
        local Mind = require("music_run.mind")
        local spot = { x = p.x, y = p.y, time = t }
        local move, sure = Mind.read(a.coach.mind, spot, Mind.lead(a.chart.plan))
        label(14, string.format("expects %s   %.0f%%", move, 100 * sure), x + 14, y + 96, gold, 336, "left")
        label(14, pick.reason or "as the song wrote it", x + 14, y + 118, dim, 336, "left")
    elseif r.f1 and not scenes then
        label(14, a.decision .. "   ·   " .. a.director.style, 70, 5, dim)
    end
    if r.f2 then
        label(
            14,
            string.format(
                "%d BPM    %.0f%%",
                r.chart.bpm or 0,
                100 * (r.chart.regularity or r.chart.confidence or 0)
            ),
            902,
            31,
            violet
        )
    end
    if r.f3 then
        card(p.x < 350 and 961 or 79, 94, 240, 133)
        local shift = p.x < 350 and 882 or 0
        for i, k in ipairs(layers) do
            label(
                14,
                r.chart.basic and ({ "LOW", "BASS", "—", "MID" })[i] or k:upper(),
                92 + shift,
                80 + i * 28,
                colors[i]
            )
            g.setColor(colors[i])
            g.rectangle("fill", 174 + shift, 86 + i * 28, 130 * sim.value(r.chart, k, t), 6)
        end
    end
    -- Converging amber markers count down to the next impact, not the spawn.
    local nextImpact, nextEvent
    for _, event in ipairs(a.active) do
        if
            event.impactTime
            and event.impactTime > t
            and (not nextImpact or event.impactTime < nextImpact)
        then
            nextImpact = event.impactTime
            nextEvent = event
        end
    end
    if r.f4 then
        local x = p.x < 450 and 856 or 80
        local y = r.f3 and 242 or 96
        local c = a.chart
        local count, shots = 0, 0
        for _, group in ipairs(a.active) do
            if group.time <= t then
                count = count + 1
                shots = shots + #(group.shots or {})
            end
        end
        local beat = 0
        for i, time in ipairs(c.beats or {}) do
            if time > t then
                break
            end
            beat = i
        end
        local lines = {
            (c.beatModel or (c.basic and "Basic" or "Stem grid"))
                .. "   /   "
                .. (c.structureModel or "Local phrases"),
            string.format("Beat %d    %.1f BPM    Pitch %.2f", beat, c.bpm or 0, sim.value(c, "pitch", t)),
            string.format(
                "%s    x%.2f    Groups %d   Shots %d",
                part and part.name or "Practice",
                part and part.speed or 1,
                count,
                shots
            ),
            nextEvent and string.format(
                "%s   /   %s   /   +%.2fs",
                nextEvent.kind,
                nextEvent.musicSource or "cue",
                nextImpact - t
            ) or "No pending impact",
            string.format(
                "Kick %.2f    Bass %.2f    Voice %.2f",
                sim.value(c, "kick", t),
                sim.value(c, "bass", t),
                sim.value(c, "vocals", t)
            ),
        }
        card(x, y, 340, 146)
        for i, line in ipairs(lines) do
            label(14, line, x + 14, y + 11 + (i - 1) * 26, i == 4 and gold or mint)
        end
    end
    if nextImpact and not scenes then
        local span = math.min(1, (nextImpact - t) / (balance.warning + 0.9)) * 84
        g.setColor(gold)
        g.circle("fill", 640 - span, 680, 4)
        g.circle("fill", 640 + span, 680, 4)
        g.line(640, 672, 640, 688)
    elseif e and t < e.time then
        local remaining = math.min(1, (e.time - t) / balance.warning)
        g.setColor(gold)
        g.rectangle("fill", 640 - 140 * remaining, 679, 280 * remaining, 3)
    end
    if r.guide and r.mode == "play" then
        lesson(r, pulse)
    end
    if r.mode == "count" then
        local bpm = math.max(1, a.chart.bpm or 120)
        local beat = math.max(0.32, math.min(0.75, 60 / bpm))
        local k = (r.count / beat) % 1
        g.setColor(0.05, 0.04, 0.14, 0.95)
        g.circle("fill", 640, 360, 76)
        g.setColor(0.25, 1, 0.8, 0.42 + 0.5 * k)
        g.setLineWidth(3)
        g.circle("line", 640, 360, 77 + 9 * k)
        label(74, tostring(math.ceil(r.count)), 520, 312, mint, 240)
        label(16, "WASD    /    MOVE", 440, 466, mint, 400)
        if r.note then
            label(16, r.note, 0, 520, gold, 1280)
        end
    elseif r.guide and r.mode == "won" then
        card(330, 254, 620, 206)
        label(36, "YOU ARE READY", 356, 284, mint, 568)
        label(19, "Every song fights its own way. Start on Relaxed", 356, 346, nil, 568)
        label(16, "Enter   Play your song      R   Again      Esc   Menu", 356, 404, dim, 568)
    elseif scenes and (r.mode == "won" or r.mode == "lost") then
        result(s, r, a)
    elseif r.mode ~= "play" then
        card(330, 244, 620, 232)
        local title = ({ won = "RUN COMPLETE", lost = "TRY AGAIN", interrupted = "Audio interrupted" })[r.mode]
        label(36, title or "PAUSED", 356, 270, mint, 568)
        if title then
            label(
                19,
                string.format(
                    "Score  %d     Best  %d     Streak  %d     Grazes  %d",
                    math.floor(score.points),
                    math.floor(r.best),
                    score.maximum,
                    score.grazes
                ),
                330,
                327,
                gold,
                620
            )
            local rank, stars = require("music_run.score").rank(a)
            label(
                16,
                (
                    r.mode == "won" and ("Rank " .. rank .. " " .. string.rep("*", stars))
                    or ("Hits from " .. (a.worst or "none"))
                )
                    .. "   /   Perfect "
                    .. m.clean
                    .. "   /   Rhythm "
                    .. score.rhythm
                    .. "   /   Retries "
                    .. m.retries,
                356,
                386,
                pink,
                568
            )
            if r.unsaved then
                label(14, "Score not saved", 330, 450, pink, 620)
            end
            label(
                16,
                string.format(
                    "Time   %s       Dodged   %d       Hits   %d",
                    menu.clock(a.time - r.start),
                    a.dodged or 0,
                    m.hits
                ),
                356,
                358,
                dim,
                568
            )
        end
        label(
            16,
            r.mode == "lost" and #m.checkpoints > 1 and "Enter   Checkpoint      R   Restart      Esc   Menu"
                or title and "R   Retry      Esc   Menu"
                or "Enter   Resume      Esc   Menu",
            356,
            409,
            nil,
            568
        )
    end
    g.pop()
end
