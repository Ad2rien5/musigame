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
local D = require("music_run.director")
local Stage = require("music_run.stage")
local BarrageView = require("music_run.barrage_view")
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

-- The orchestra strip shows the rhythm to anyone playing without sound.
local function orchestra(a)
    local t = a.time
    for i, voice in ipairs(require("music_run.orchestra").stems) do
        local lit = voice == "vocals" and sim.value(a.chart, "vocals", t) or 0
        for _, e in ipairs(a.active) do
            if e.stem == voice and t >= e.time then
                lit = math.max(lit, 1 - (t - e.time) / 0.22)
            end
        end
        local c = BarrageView.colors[voice]
        local x = 640 + (i - 3.5) * 82
        g.setColor(c[1], c[2], c[3], 0.12 + 0.6 * lit)
        g.rectangle("fill", x - 38, 670 - 3 * lit, 76, 24 + 3 * lit, 6)
        g.setColor(c[1], c[2], c[3], 0.5 + 0.5 * lit)
        g.rectangle("line", x - 38, 670 - 3 * lit, 76, 24 + 3 * lit, 6)
        label(14, voice == "vocals" and "VOICE" or voice:upper(), x - 38, 674, lit > 0.4 and { 1, 1, 1 } or c, 76)
    end
end

local function hazard(a, e)
    if e.stem then
        return BarrageView.voice(a, e)
    end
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
    -- Expand the playfield without scaling HUD typography or collision units.
    g.push("all")
    local zoom = 1.052
    g.translate(640, 360)
    g.scale(zoom)
    g.translate(-640, -360)
    Stage.background(a, s.effects)
    local sx, sy, sc = require("front.screen").transform()
    g.intersectScissor(
        sx + (640 - 576 * zoom) * sc,
        sy + (360 - 288 * zoom) * sc,
        1152 * zoom * sc,
        576 * zoom * sc
    )
    if a.chart.barrage then
        BarrageView.boss(a)
    end
    if a.scout and a.scout.item == a.memory.events[a.index] then
        local u = a.scout
        Stage.enemy("hunter", u.x, u.y, p.x - u.x, p.y - u.y, violet)
    end
    for _, e in ipairs(a.active) do
        hazard(a, e)
    end
    if r.hit and t - r.hit < 0.38 then
        local u = (t - r.hit) / 0.38
        g.setColor(1, 0.35, 0.4, 1 - u)
        g.setLineWidth(4)
        g.rectangle("line", 67, 75, 1146, 570, 8)
        g.circle("line", p.x, p.y, 16 + 58 * u)
        g.setLineWidth(1)
        label(16, "-1", p.x - 24, p.y - 36 - u * 32, pink, 48)
    end
    Stage.ship(a, s.effects)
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
        label(14, a.perfect == a.spark and "ON BEAT" or "GRAZE", p.x - 45, p.y - 38, mint, 90)
    end
    g.pop()
    g.setColor(0.024, 0.024, 0.079, 0.94)
    g.rectangle("fill", 0, 0, 1280, 56)
    g.rectangle("fill", 0, 664, 1280, 56)
    for i = 1, a.chart.plan and balance.lives or 5 do
        g.setColor(i <= a.hp and mint or dim)
        g.rectangle(i <= a.hp and "fill" or "line", 42 + i * 25, 36, 19, 9, 3)
    end
    local m = a.memory
    local part = m.parts[m.index]
    local accent = part and part.id and colors[1 + part.id % 4] or mint
    local caption = "LV " .. a.level .. "   " .. D.names[a.level]
    if part and part.id then
        caption = caption
            .. "    /    "
            .. (part.visit and part.visit > 1 and "REPRISE " or "PHRASE ")
            .. (1 + part.id)
    end
    if a.chart.plan and not r.guide then
        caption = (part and part.name:upper() or "FINISH") .. "   /   " .. a.chart.plan.profile.boss
        if part and part.restUntil and t < part.restUntil then
            caption = "BREATHE   /   " .. part.name:upper()
        elseif part and (part.visit or 0) > 1 then
            caption = caption .. "   /   REPRISE"
        end
    end
    label(16, caption, 390, 21, accent, 500)
    local score = a.score
    label(16, string.format("%07d   x%.1f", math.floor(score.points), score.mult), 228, 28, mint)

    if a.chart.plan then
        g.setColor(dim)
        g.rectangle("fill", 213, 49, 135, 2)
        g.setColor(gold)
        g.rectangle("fill", 213, 49, 135 * (score.bonus > t and (score.bonus - t) / 5 or score.flow / 100), 3)
        if score.bonus > t then
            label(14, "FLOW x2", 210, 7, gold, 140)
        end
    end
    if m.flash and t - m.flash < 0.85 then
        label(14, "CLEAN", 800, 23, mint, 90)
    end
    local function progress(at)
        return 500 * (at - r.start) / (a.finish - r.start)
    end
    g.setColor(dim)
    g.rectangle("fill", 390, 48, 500, 2)
    g.setColor(accent)
    g.rectangle("fill", 390, 47, progress(t), 4)
    for i = 2, #m.levels do
        local at = m.levels[i]
        g.setColor(at <= t and mint or dim)
        g.circle("fill", 390 + progress(at), 49, 4)
    end
    label(24, menu.clock(a.finish - t), 997, 23, mint, 217, "right")
    local composed = a.chart.plan and a.chart.plan.events
    local e = a.active[#a.active]
    if composed then
        orchestra(a)
        e = nil
        for _, other in ipairs(a.active) do
            if not other.stem and other.stop > t then
                e = other
            end
        end
    end
    label(
        16,
        a.silent and "REST"
            or e and (e.kind:upper() .. "    /    " .. tips[e.kind])
            or composed and "" or "Move with WASD or arrows",
        64,
        671,
        gold
    )
    label(
        14,
        r.guide and "Enter   Play     R   Rehearse     Esc   Menu"
            or "Esc   Pause    /    R   Retry    /    4   Music",
        740,
        674,
        dim,
        475,
        "right"
    )
    if r.f1 then
        label(
            14,
            a.decision
                .. "   ·   "
                .. a.director.style
                .. (a.risk and string.format("   Risk %.0f%%", 100 * a.risk) or ""),
            70,
            5,
            dim
        )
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
    if composed then
        g.setLineWidth(1)
    elseif nextImpact then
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
        local hint = t < 6 and "WASD    /    Guide the white core through gaps"
            or t < 9 and "Leave the amber target before the beat"
            or t < 12 and "Slip between falling diamonds"
            or t < 15 and "Move ahead of the laser sweep"
            or t < 18 and "Watch both flanks"
            or t < 21 and "Amber is safe until the beat releases the burst"
            or "Skim on the beat for bonus points"
        card(398, 592, 484, 39)
        label(16, hint, 398, 602, mint, 484)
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
            r.guide and r.mode == "won" and "Enter   Play      R   Rehearse      Esc   Menu"
                or r.mode == "lost" and #m.checkpoints > 1 and "Enter   Checkpoint      R   Restart      Esc   Menu"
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
