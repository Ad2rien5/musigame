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
local Chamber = require("music_run.chamber")
local Stage = require("music_run.stage")
local Orchestra = require("music_run.orchestra")
local MachineView = require("music_run.machine_view")
local Glow = require("front.glow")
local Sparks = require("front.sparks")
local Screen = require("front.screen")
local Making = require("front.making")
local Tour = require("music_run.tour")
local Practice = require("music_run.practice")
local function card(x, y, w, h)
    g.setColor(0.075, 0.085, 0.16)
    g.rectangle("fill", x, y, w, h, 10)
end
local function selection(s, r)
    -- Prepare every picture now, so the first bar never stutters.
    MachineView.warm()
    Glow.warm()
    local name = s.track.name
    if r.mode == "design" then
        -- The AI at work: what it hears and how far it is.
        local tried, fitting = r.tried or 0, r.heard == "balance"
        Making.draw(
            name,
            fitting and 4 or 3,
            fitting and 0.5 or tried / 240,
            fitting and "Simulated players play the whole song on every mode"
                or tried > 1 and string.format(
                    "%s%d attacks tried so far",
                    r.heard and "It hears " .. r.heard .. "   ·   " or "",
                    tried
                )
                or "",
            "Enter   Start now with known machines          Esc   Back"
        )
        return
    end
    Making.draw(name, 2, 1, "The full analysis goes on in the background", "Esc   Back")
end

--- The camera answers strong moments. It follows song time, so pausing holds it.
local function jolt(s, a)
    if not (s.effects and s.shake) then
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
    local blow = a.blow
    if blow then
        kick(blow.time, 0.25, blow.perfect and 4 or 0, blow.perfect and 0.025 or 0.008)
        kick(blow.land, 0.4, blow.perfect and 10 or 4, blow.perfect and 0.03 or 0.01)
    end
    local scene = Orchestra.scene(a.chart.plan, t)
    if scene and scene.special == "rush" then
        kick(scene.time, 0.6, 5, 0.04)
    end
    return x, y, punch
end

--- How much larger the arena is drawn. It fills the window up to a line for the song above
-- and one for messages below. Lessons and practice need more room for theirs.
local function size(r)
    local x1, y1, x2, y2 = Screen.bounds()
    local rim = (r.guide or r.practice) and 112 or 80
    return math.min((x2 - x1) / 1152, (y2 - y1 - rim) / 576)
end

local function field(s, a)
    local r = s.run
    local t, p = a.time, a.player
    -- Expand the playfield without scaling HUD typography or collision units.
    g.push("all")
    -- Every kick punches the camera a little. Hits and controls stay unscaled.
    local kick = s.effects and sim.value(a.chart, "kick", t) or 0
    kick = kick * (1 - 0.6 * (a.crowd and a.crowd.level or 0))
    local zoom = size(r)
    local jx, jy, punch = jolt(s, a)
    g.translate(640 + jx, 360 + jy)
    g.scale(zoom * (1 + 0.014 * kick + punch))
    g.translate(-640, -360)
    g.push()
    g.translate(640, 360)
    g.scale(1 / zoom)
    g.translate(-640, -360)
    Stage.background(a, s.effects, Screen.bounds())
    g.pop()
    Stage.edge(a, s.effects)
    local sx, sy, sc = Screen.transform()
    g.intersectScissor(
        sx + (640 - 576 * zoom) * sc,
        sy + (360 - 288 * zoom) * sc,
        1152 * zoom * sc,
        576 * zoom * sc
    )
    MachineView.scene(a)
    -- What belongs to the ship may reach over the edge of the room.
    g.setScissor()
    -- The flash goes on fading while the picture of a lost run stands still.
    local since = r.hit and t - r.hit + (r.ending and r.ending.age or r.mode == "play" and 0 or 1) or 9
    if since < 0.38 then
        local u = since / 0.38
        g.setColor(1, 0.1, 0.25, 0.3 * require("front.comfort").flash * (1 - u))
        local w, h, round = Chamber.at(a.chart.plan, t)
        local walls = Chamber.outline(w - 3, h - 3, round)
        g.polygon("fill", walls)
        g.setColor(1, 0.35, 0.4, 1 - u)
        g.setLineWidth(4)
        g.polygon("line", walls)
        g.circle("line", p.x, p.y, 16 + 58 * u)
        g.setLineWidth(1)
    end
    MachineView.power(a)
    if s.effects then
        Sparks.draw(a, r.hit)
    end
    Stage.ship(a, s.effects, r.hit)
    g.pop()
end

--- The song as one thin line along the top of the window.
local function thread(a, start)
    local left, top, right = Screen.bounds()
    local t, x0, y = a.time, left + 28, top + 14
    local width = right - left - 56
    for _, x in ipairs(a.chart.plan.scenes) do
        local from = x0 + width * math.max(0, x.time - start) / (a.finish - start)
        local to = x0 + width * math.min(1, (x.stop - start) / (a.finish - start)) - 3
        g.setColor(0.75, 0.78, 1, 0.16)
        g.rectangle("fill", from, y, math.max(1, to - from), 3)
        if t > x.time then
            local u = math.min(1, (t - x.time) / (x.stop - x.time))
            local note = a.memory.scenes and a.memory.scenes[x.index]
            local tone = u >= 1 and note and note.clean and mint or { 0.75, 0.78, 1 }
            g.setColor(tone[1], tone[2], tone[3], 0.9)
            g.rectangle("fill", from, y, math.max(1, (to - from) * u), 3)
        end
    end
end

--- A dark strip along the bottom of the window.
local function footer()
    local x1, _, x2, y2 = Screen.bounds()
    g.setColor(0.024, 0.024, 0.079, 0.94)
    g.rectangle("fill", x1, 664, x2 - x1, y2 - 664)
end

local function shade(alpha)
    local x1, y1, x2, y2 = Screen.bounds()
    g.setColor(0.02, 0.02, 0.06, alpha)
    g.rectangle("fill", x1, y1, x2 - x1, y2 - y1)
end

--- The lesson of the tutorial below the arena: what to do and how far it is.
local function lesson(r, pulse)
    local Guide = require("music_run.guide")
    local l, n, goal = Guide.lessons[r.lesson], Guide.progress(r)
    footer()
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

--- Practice: how many clean rounds in a row, how far this one is and how fast it goes.
local function rounds(r, a)
    local p = r.practice
    footer()
    label(24, "PRACTICE", 34, 671, mint)
    label(
        14,
        Practice.speeds[p.speed] == 1 and "Full speed"
            or math.floor(100 * Practice.speeds[p.speed]) .. "% speed",
        34,
        699,
        dim
    )
    local text = p.hurt > 0
            and "Hit " .. p.hurt .. (p.hurt == 1 and " time" or " times") .. ". The next round starts fresh"
        or p.known and "You know this part. R plays the song from the start"
        or "Get through it without a hit, " .. Practice.goal .. " times in a row"
    label(19, text, 240, 671, p.hurt > 0 and pink or p.known and mint or nil, 780)
    for i = 1, Practice.goal do
        menu.tick(630 + 26 * (i - 1), 706, i <= p.clean and mint or nil)
    end
    g.setColor(mint[1], mint[2], mint[3], 0.8)
    g.rectangle("fill", 0, 662, 1280 * math.max(0, math.min(1, (a.time - p.from) / (p.to - p.from))), 3)
    label(14, "Q / E   Slower / faster", 1020, 674, dim, 226, "right")
    label(14, "R   Song      Esc   Pause", 1020, 697, dim, 226, "right")
end

--- The three stars of the song, the run on one map, one sentence and the next goal.
local function result(r, a)
    local m, score, plan = a.memory, a.score, a.chart.plan
    local shown = r.shown or 9
    local Score, Power = require("music_run.score"), require("music_run.power")
    shade(0.62)
    card(170, 84, 940, 548)
    local title = ({ won = a.broken and "MACHINE BROKEN" or "SONG SURVIVED", lost = "THE MACHINE WINS" })[r.mode]
    if r.mode == "lost" then
        title = string.format(
            "%s  AT %d%%",
            title,
            math.floor(100 * (a.time - plan.start) / (a.finish - plan.start))
        )
    end
    label(24, title, 170, 106, r.mode == "won" and mint or pink, 940)
    local rolled = 1 - (1 - math.min(1, shown / 1.2)) ^ 3
    label(52, string.format("%d", math.floor(score.points * rolled)), 170, 138, nil, 940)
    local best = r.mode == "won" and score.points >= r.best and "New best" or "Best  " .. math.floor(r.best)
    best = (r.freshStar and "New star      " or "") .. best
    label(16, balance.modes[a.chart.mode or "normal"].name .. "      " .. best, 170, 204, dim, 940)
    local all, now = r.stars or {}, Score.stars(a, r.mode == "won")
    local n, need = Power.cracks(a)
    local list = {
        { "done", "Finish the song", r.mode == "won" and "Done" or "Not yet" },
        {
            "broke",
            "Break the machine",
            a.broken and "Broken" or math.floor(100 * math.min(1, n / need)) .. "%",
        },
        { "clean", "At most " .. Score.few .. " hits", m.hits .. (m.hits == 1 and " hit" or " hits") },
    }
    for i, x in ipairs(list) do
        local px = 640 + (i - 2) * 250
        -- A star of this run shines, one from an earlier run is kept, the others wait.
        -- They come one after the other.
        local u = now[x[1]] and math.max(0, math.min(1, (shown - 0.35 * i) / 0.25)) or 1
        menu.star(
            px,
            262,
            27 * (1 + 0.6 * math.sin(math.pi * u)),
            all[x[1]] and u > 0 and gold or nil,
            now[x[1]] and u > 0
        )
        label(16, x[2], px - 120, 297, all[x[1]] and nil or dim, 240)
        label(
            14,
            all[x[1]] and not now[x[1]] and "Earned before" or x[3],
            px - 120,
            320,
            now[x[1]] and gold or dim,
            240
        )
    end
    local left, wide, floor, high = 214, 852, 462, 88
    local function at(t)
        return left + wide * math.max(0, math.min(1, (t - plan.start) / (a.finish - plan.start)))
    end
    for i = 0, 141 do
        local t = plan.start + (a.finish - plan.start) * i / 142
        local h = 8 + (high - 8) * sim.value(a.chart, "heat", t)
        local seen = t <= a.time
        local scene = Orchestra.scene(plan, t)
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
    local x = 214
    for _, k in ipairs({ { pink, "Hit" }, { mint, "Strike" }, { gold, "Drop" } }) do
        g.setColor(k[1])
        g.circle("fill", x + 5, 480, 4)
        label(14, k[2], x + 15, 471, dim, 60, "left")
        x = x + 74
    end
    -- What the AI learned about the player, or where the hits came from if there were many.
    local story = m.hits < 3 and require("music_run.mind").story(a) or require("music_run.report").comment(a)
    label(16, story, 190, 500, { 0.78, 0.7, 1 }, 900)
    label(19, Score.next(a, all), 190, 528, gold, 900)
    local task = r.task
    if task then
        -- The boss of a city asks for one thing more.
        local text = task.fresh and Tour.cities[task.city].name:upper() .. " PASSED"
            or string.format("%s   ·   %d of %d", task.text, task.n, task.goal)
        menu.tick(644 - 0.5 * menu.width(16, text) - 18, 567, task.passed and mint or nil)
        label(16, text, 190, 558, task.passed and mint or nil, 900)
    end
    local keys = {}
    keys[1] = r.mode == "won" and "Enter   Continue" or #m.checkpoints > 1 and "Enter   Checkpoint" or nil
    keys[#keys + 1] = "R   Again"
    keys[#keys + 1] = r.weak and "P   Practice the hard part" or nil
    keys[#keys + 1] = "L   Next mode"
    keys[#keys + 1] = "Esc   Back"
    label(
        16,
        table.concat(keys, "        ") .. (r.unsaved and "      Score not saved" or ""),
        170,
        596,
        dim,
        940
    )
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
    local score = a.score
    -- Lives and power are drawn around the ship. The rest of the picture belongs to the song.
    local pulse = sim.value(a.chart, "pulse", t)
    local _, y1, x2, y2 = Screen.bounds()
    if not r.guide and not r.practice then
        thread(a, r.start)
        -- The score is quiet and lights up when something gave points.
        local seen = r.counted
        if not seen or seen.arena ~= a then
            seen = { arena = a, points = score.points, at = -9 }
            r.counted = seen
        elseif score.points - seen.points >= 20 then
            seen.at = t
        end
        seen.points = score.points
        local lit = math.max(0, 1 - (t - seen.at) / 0.5)
        local text = string.format("%d", math.floor(score.points))
        if r.mode == "count" then
            text = ""
        elseif score.mult > 1 then
            text = string.format("x%.1f     %s", score.mult, text)
        end
        label(
            19,
            text,
            x2 - 328,
            y1 + 24,
            { 1 - 0.7 * lit, 1, 1 - 0.16 * lit, 0.55 + 0.45 * lit },
            300,
            "right"
        )
    end
    if r.mode == "play" then
        local zoom = size(r)
        local px, py = 640 + zoom * (p.x - 640), 360 + zoom * (p.y - 360)
        local healed = a.healed and t - a.healed or 9
        if healed < 1.4 then
            label(
                16,
                "+1",
                px - 40,
                py - 74 - 14 * healed,
                { mint[1], mint[2], mint[3], math.min(1, 2.8 - 2 * healed) },
                80
            )
        elseif score.flow >= 100 and (a.blows or 0) < 3 and not r.guide then
            -- After three strikes everybody knows the key.
            label(
                14,
                "SPACE",
                px - 40,
                p.y > 560 and py - 74 or py + 52,
                { mint[1], mint[2], mint[3], 0.6 + 0.4 * pulse },
                80
            )
        end
    end
    if r.mode == "play" then
        if r.f2 then
            MachineView.rhythm(a)
        elseif not r.guide and not r.practice then
            local title, text, color, alpha = MachineView.message(a)
            if title then
                -- One line below the arena.
                local w = menu.width(19, title)
                local x = 640 - (w + 18 + menu.width(16, text)) / 2
                label(19, title, x, y2 - 33, { color[1], color[2], color[3], alpha }, w + 8, "left")
                label(16, text, x + w + 18, y2 - 31, { 1, 1, 1, 0.85 * alpha }, 900, "left")
            end
        end
    elseif r.mode == "count" and not r.note and not r.practice then
        label(14, "Esc   Pause      /      R   Again      /      4   Music", 240, y2 - 30, dim, 800)
    end
    local scene = Orchestra.scene(a.chart.plan, t)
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
    local nextEvent
    for _, event in ipairs(a.active) do
        if event.impactTime > t and (not nextEvent or event.impactTime < nextEvent.impactTime) then
            nextEvent = event
        end
    end
    if r.f4 then
        local x = p.x < 450 and 856 or 80
        local y = r.f3 and 242 or 96
        local c = a.chart
        local count, shots, part = 0, 0, a.memory.parts[a.memory.index] or a.memory.parts[1]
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
            string.format("%s    x%.2f    Groups %d   Shots %d", part.name, part.speed, count, shots),
            nextEvent and string.format(
                "%s   /   %s   /   +%.2fs",
                nextEvent.kind,
                nextEvent.musicSource or "cue",
                nextEvent.impactTime - t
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
    if r.mode == "ending" then
        local u = math.min(1, r.ending.age / r.ending.long)
        shade(0.62 * u)
    end
    if r.guide and r.mode == "play" then
        lesson(r, pulse)
    elseif r.practice then
        rounds(r, a)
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
        if not r.practice then
            label(24, menu.fit(24, s.track.name, 700), 0, 196, nil, 1280)
            local _, goal, task = Tour.task(s.track.id, a)
            label(
                16,
                goal and "Boss of the city   ·   " .. task or balance.modes[a.chart.mode or "normal"].name,
                0,
                230,
                goal and gold or dim,
                1280
            )
        end
        label(16, "WASD   Move          SPACE   Strike when your ring is full", 340, 466, mint, 600)
        if r.note then
            label(16, r.note, 0, 520, gold, 1280)
        end
        if r.fitted then
            label(16, r.fitted, 340, 494, dim, 600)
        end
    elseif r.guide and r.mode == "won" then
        card(330, 254, 620, 206)
        label(36, "YOU ARE READY", 356, 284, mint, 568)
        label(19, "Every song fights its own way. Start on Relaxed", 356, 346, nil, 568)
        label(16, "Enter   Play your song      R   Again      Esc   Menu", 356, 404, dim, 568)
    elseif r.mode == "won" or r.mode == "lost" then
        result(r, a)
    elseif r.mode ~= "play" and r.mode ~= "ending" then
        card(330, 270, 620, 180)
        label(36, r.mode == "interrupted" and "Audio interrupted" or "PAUSED", 356, 302, mint, 568)
        label(
            16,
            r.mode == "interrupted" and "R   Again      Esc   Back"
                or "Enter   Resume      R   Again      Esc   Back",
            356,
            384,
            nil,
            568
        )
    end
    g.pop()
end
