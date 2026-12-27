local balance = require("music_run.balance")
-- Simulation uses the audio clock and a 1152 x 576 field in screen coordinates.
local M = {}
local Level = require("music_run.level")
local Impact = require("music_run.impact")
local Machines = require("music_run.machines")
local Minions = require("music_run.minions")
local Attacks = require("music_run.attacks")
local Power = require("music_run.power")
local Steps = require("music_run.steps")
local Voices = require("music_run.voices")
function M.compile(c, boss, path)
    require("music_run.timeline").attach(c, path)
    M.prepare(c)
    Level.install(c, M.value, boss)
    return c
end
--- Rebuild the level of a compiled chart from a design.
function M.redesign(c, design)
    c.plan.events = require("music_run.orchestra").compose(c, c.plan, M.value, design)
    c.plan.design = design
    return c
end
local B = require("music_run.barrage")
local Ribbon = require("music_run.ribbon")
local Risk = require("music_run.risk")
local Hunters = require("music_run.hunters")
local Director = require("music_run.director")
local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Memory = require("music_run.memory")
local function limit(x, a, b)
    return math.max(a, math.min(b, x))
end
function M.value(c, k, t)
    local v = c.features[k]
    if not v then
        return 0
    end
    local i = math.max(0, t * c.fps)
    local n = math.floor(i)
    local a = v[n + 1] or 0
    return a + ((v[n + 2] or a) - a) * (i - n)
end

function M.basic(track)
    local e = track.events
    local f = {
        energy = track.levels,
        drums = {},
        bass = {},
        vocals = {},
        other = {},
        pitch = {},
        timbre = {},
        kick = {},
        hat = {},
        snare = {},
    }
    for i, b in ipairs(track.bands) do
        f.bass[i], f.other[i], f.timbre[i] = b[1], b[2], b[3]
        f.drums[i], f.kick[i], f.hat[i], f.snare[i] = b[1], b[1], b[3], b[2]
        f.pitch[i], f.vocals[i] = 0.5 + b[2] * 0.35 - b[1] * 0.35, 0
    end
    local events = {}
    for i, v in ipairs(e.list) do
        local b = track.bands[1 + math.floor(v.time * 25)] or { 0, 0, 0 }
        local kind = b[1] > 0.62 and "ring"
            or b[3] > 0.65 and "tiles"
            or b[2] > 0.5 and "flow"
            or i % 2 == 0 and "beam"
            or "gate"
        events[#events + 1] = { kind = kind, time = v.time, phrase = i, power = v.intensity }
    end
    return {
        basic = true,
        features = f,
        fps = 25,
        bpm = e.bpm or 0,
        confidence = #(e.beats or {}) >= 8 and 0.25 or 0,
        gameplayEvents = events,
        selectedStart = track.preview or 0,
        beats = e.beats,
        duration = track.duration,
    }
end

--- Move only as fast as an unassisted player can follow.
function M.prepare(c)
    Hunters.prepare(c, M.value)
    c.rest = {}
    local clock, beat, flow = { 0 }, 1, { 0.44 }
    for i = 2, #c.features.energy do
        local t = (i - 1) / c.fps
        local beats = c.beats or {}
        while beats[beat + 1] and beats[beat + 1] <= t do
            beat = beat + 1
        end
        local pulse = c.features.pulse[i]
        if beats[beat] and (c.regularity or c.confidence or 0) > 0.18 then
            local dt = t - beats[beat]
            pulse = dt >= 0 and limit(1 - dt / 0.21, 0, 1) or 0
        end
        local speed = 0.44
            + 0.27 * (c.features.bass[i] or 0)
            + 0.56 * math.max(pulse, (c.features.kick or {})[i] or 0)
        flow[i] = limit(speed, 0.44, 1)
        clock[i] = clock[i - 1] + flow[i] / c.fps
    end
    c.features.flowClock, c.features.flow = clock, flow
    local first
    for i = 1, #c.features.energy + 1 do
        if (c.features.energy[i] or 1) < 0.008 then
            first = first or i
        elseif first then
            if i - first >= math.ceil(0.25 * c.fps) then
                for j = first, i - 1 do
                    c.rest[j] = true
                end
            end
            first = nil
        end
    end
    c.motion = { 0 }
    c.route = { 360 }
    for i = 2, #c.features.energy do
        local t = (i - 1) / c.fps
        local target = 360 + (0.5 - M.value(c, "pitch", t)) * (300 + 172 * M.value(c, "vocals", t))
        local prev = c.route[i - 1]
        c.route[i] = prev + limit(target - prev, -175 / c.fps, 175 / c.fps)
        -- Smooth motion between accents and a brief, audible drum impulse.
        local kick = math.max(M.value(c, "kick", t), 0.65 * M.value(c, "kick", t - 0.04))
        c.motion[i] = c.motion[i - 1]
            + (
                    0.28
                    + 0.5 * M.value(c, "bass", t)
                    + 1.55 * kick
                    + 0.6 * M.value(c, "snare", t)
                    + 0.64 * c.features.pulse[i]
                )
                * c.features.tempo[i]
                / c.fps
    end
    c.features.motion, c.features.route = c.motion, c.route
    return c
end

-- One geometry definition for previews, the route filter and contact tests.
function M.shape(c, e, t, forecast)
    if e.swarm then
        return Minions.shape(e, t)
    end
    if e.machine and not e.shots then
        return Machines.shape(e, t, e.gate and M.value(c, "flowClock", t))
    end
    if e.motion and e.shots then
        return Impact.shape(c, e, t, M.value, forecast)
    end
    if e.barrage then
        return B.shape(c, e, t, M.value)
    end
    if e.actor then
        return Hunters.shape(c, e, t, M.value)
    end
    if e.shots then
        return Shots.shape(e, t, M.value(c, "motion", t))
    end
    local v = M.value
    local u = limit((t - e.time) / e.life, 0, 1)
    local d = e.span
    local phase = d > 0.001 and limit((v(c, "motion", t) - e.origin) / d, 0, 1) or u
    if e.phase and (e.kind == "gate" or e.kind == "ring") then
        local dt = t - e.time
        phase = dt <= 0.9 and 0.5 * dt / 0.9 or 0.5 + 0.5 * (dt - 0.9) / (e.life - 0.9)
    end
    local gap = e.gap
    local y = limit(
        v(c, "route", (e.reference or e.time) + (e.kind == "gate" and e.life * 0.5 or t - e.time)) + e.offset,
        100 + gap,
        620 - gap
    )
    if e.kind == "gate" then
        return { x = e.flip and 64 + 1152 * phase or 1216 - 1152 * phase, y = y, gap = gap }
    elseif e.kind == "flow" then
        return { y = y, gap = gap + 40 * (1 - v(c, "bass", t)) + 260 * math.max(0, 1 - u * 4) }
    elseif e.kind == "ring" then
        return { r = math.max(1, 740 * (1 - phase)), angle = e.angle + e.spin * phase, arc = 0.91 + gap / 360 }
    elseif e.kind == "beam" then
        return { angle = e.angle + e.spin * phase }
    end
    return { col = e.col, row = e.row, shift = e.shift }
end

local function danger(kind, h, x, y, pad)
    if h.waiting then
        return false
    end
    if h.disc or h.band or h.rects or h.wedges or h.lines or h.beams or h.spot or h.blocks or h.arcs then
        return Machines.danger(h, x, y, pad)
    end
    if h.shots then
        return Shots.danger(h, x, y, pad)
    end
    if kind == "gate" then
        return math.abs(x - h.x) < 14 + pad and math.abs(y - h.y) > h.gap - pad
    end
    if kind == "flow" then
        return math.abs(y - h.y) > h.gap - pad
    end
    if kind == "ring" then
        local dx, dy = x - 640, y - 360
        local r = math.sqrt(dx * dx + dy * dy)
        return math.abs(r - h.r) < 12 + pad
            and dx * math.cos(h.angle) + dy * math.sin(h.angle) < r * math.cos(h.arc) + pad
    end
    if kind == "beam" then
        return math.abs((x - 640) * math.sin(h.angle) - (y - 360) * math.cos(h.angle)) < 9 + pad
    end
    local col, row = math.floor((x - 64) / 144), math.floor((y - 72) / 144)
    return (col + 2 * row + h.shift) % 4 == 0 or (row == h.row and col == h.col)
end
M.danger = danger

--- A diagonal grid step is 48.2 px. The player can walk 53.75 px per slice.
local directions =
    { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local function safe(a, candidate)
    local p = a.player
    local list = { candidate }
    for _, e in ipairs(a.active) do
        list[#list + 1] = e
    end
    local frames, dead = {}, {}
    local slices = (candidate.barrage or candidate.phase) and math.ceil((candidate.stop - a.time) * 8) or 24
    for k = 1, slices * 4 do
        local t = a.time + k / 32
        local frame = {}
        for _, e in ipairs(list) do
            if t >= e.time and t <= e.stop then
                frame[#frame + 1] = { kind = e.kind, h = M.shape(a.chart, e, t, true) }
            end
        end
        frames[k] = frame
    end

    -- Test intermediate points on each edge. A complete route ends the search.
    local function clear(k, x, y, dx, dy)
        for sub = 1, 4 do
            for _, g in ipairs(frames[4 * k + sub]) do
                if danger(g.kind, g.h, x + dx * sub / 4, y + dy * sub / 4, 15) then
                    return false
                end
            end
        end
        return true
    end
    local budget = 4000
    local function visit(k, col, row, x, y)
        if k == slices then
            return true
        end
        local key = k * 576 + row * 32 + col
        if dead[key] or budget <= 0 then
            return false
        end
        budget = budget - 1
        dead[key] = true
        for _, d in ipairs(directions) do
            local i, j = col + d[1], row + d[2]
            if i >= 0 and i < 32 and j >= 0 and j < 18 then
                local u, v = 82 + i * 36, 88 + j * 32
                local dx, dy = u - x, v - y
                if
                    dx * dx + dy * dy <= (430 / 8) ^ 2
                    and clear(k, x, y, dx, dy)
                    and visit(k + 1, i, j, u, v)
                then
                    return true
                end
            end
        end
        return false
    end
    return visit(0, math.floor((p.x - 64) / 36), math.floor((p.y - 72) / 32), p.x, p.y)
end
M.safe = safe

local lifetime = { gate = 2.65, flow = 3.65, ring = 2.15, beam = 1.85, tiles = 0.31 }
local function obstacle(a, item, kind, intensity, level)
    local c, p, t = a.chart, a.player, item.time
    local phase = item.phrase or 0
    local sign = phase % 2 == 0 and 1 or -1
    local e = {
        kind = kind,
        time = t,
        life = lifetime[kind],
        origin = M.value(c, "motion", t),
        gap = 145 - 36 * intensity - 4 * (level - 1) + (a.director.recovery and 24 or 0),
        offset = limit((360 - p.y) * 0.45, -90, 90),
        angle = math.atan2 and math.atan2(p.y - 360, p.x - 640) or math.atan(p.y - 360, p.x - 640),
        spin = sign * (0.7 + M.value(c, "timbre", t) * 1.3),
        flip = p.x < 640,
        row = math.floor((p.y - 72) / 144),
        col = math.floor((p.x - 64) / 144),
        shift = phase % 4,
    }
    if item.phase and (kind == "gate" or kind == "flow") then
        e.gap = e.gap * balance.gapScale
    end
    if e.kind == "ring" then
        e.angle = e.angle + sign * 1.12
    end
    if e.kind == "beam" then
        e.angle = e.angle - 0.45 * e.spin
    end
    if e.kind == "gate" then
        e.offset = p.y < 360 and 128 or -128
    elseif e.kind == "flow" then
        e.offset = p.y < 360 and 58 or -58
    end
    Memory.apply(item, e)
    e.stop = e.time + e.life
    e.span = M.value(c, "motion", math.min(c.duration - 0.04, e.stop)) - e.origin
    if e.stop > c.duration then
        e.span = 0
    end
    return e
end

local function accept(a, item, e)
    local stats = a.stats
    for _ = 1, 3 do
        if safe(a, e) then
            if item.slot then
                if e.actor then
                    item.slot.actor = e.kind
                elseif e.shots then
                    item.slot.paths = item.slot.paths or e.shots
                else
                    item.slot.geometry = item.slot.geometry or e
                end
            end
            if a.trace or (a.model and not a.noAI) then
                local x = e.features
                    or Risk.vector(a, e.time, e.kind, Director.level(a.memory, e.time), M.value)
                if a.trace then
                    a.trace[#a.trace + 1] = { x = x, event = e }
                end
                if a.model and not a.noAI then
                    a.risk = Risk.predict(a.model, x)
                end
            end
            a.active[#a.active + 1] = e
            stats.kinds[e.kind] = (stats.kinds[e.kind] or 0) + 1
            a.lastFamily = e.shots and "bullet" or "obstacle"
            if e.shots then
                a.director.last = e.kind
                a.usage = a.usage or {}
                a.usage[e.kind] = (a.usage[e.kind] or 0) + 1
            end
            local cue = ({
                hunter = "kick",
                orbit = "bass",
                intercept = "snare",
                echo = "vocals",
                swarm = "hat",
                sentinel = "accent",
                fan = "snare",
                pulse = "kick",
                predict = "velocity",
                cross = "hat",
                flow = "pitch",
                tiles = "hat",
                gate = "snare",
                ring = "bass",
                beam = "timbre",
            })[e.kind]
            a.decision = e.kind
                .. " / "
                .. (item.visit and item.visit > 1 and "reprise" or cue or e.accent or "pulse")
            return true
        end
        stats.rejected = stats.rejected + 1
        if e.shots then
            if #e.shots <= 1 then
                break
            end
            local reduced = {}
            for i = 1, math.ceil(#e.shots / 2) do
                reduced[i] = e.shots[e.barrage and 2 * i - 1 or i]
            end
            e.shots = reduced
        else
            e.gap = e.gap + 32
            e.spin = e.spin * 0.65
            e.angle = e.angle + 1
        end
    end
    stats.skipped = stats.skipped + 1
    a.decision = "No route / skipped"
    return false
end

local function schedule(a, item)
    local t = item.time
    local intensity = M.value(a.chart, "energy", t)
    if t >= a.finish or t - a.time < (item.machine and 0.3 or 0.75) or intensity < 0.025 then
        return
    end
    local level = Director.level(a.memory, t)
    if item.machine then
        if a.broken and item.step and item.step % 2 == 0 and not item.support and item.scene.index <= a.chart.plan.last.index + 1 then
            -- The song breathes out for one scene after the machine fell apart.
            return
        end
        if item.show and t < (a.mercy or 0) + (a.chart.mode == "easy" and 1 or 0) then
            return
        end
        if item.support then
            a.active[#a.active + 1] = Minions.fire(a, item, M.value)
            return
        end
        -- Whoever stops reading the music gets a personal visit.
        local d = a.director
        local still = a.chart.classic and (d.style == "camping" or d.style == "edge" or d.anchor and t - d.anchor.time > 5)
        if still and not item.scene.special and (not a.lastAim or t - a.lastAim > balance.aimCooldown) then
            a.lastAim = t
            a.active[#a.active + 1] = Minions.fire(a, setmetatable({ visitor = true }, { __index = item }), M.value)
            a.notice = {
                time = a.time,
                text = (d.style == "edge" and "YOU HUG THE EDGE" or "YOU STAND STILL") .. "   >   TWEETER",
            }
        end
        for _, e in ipairs(Attacks.make(a, item, M.value)) do
            a.active[#a.active + 1] = e
        end
        a.stats.kinds[item.pattern] = (a.stats.kinds[item.pattern] or 0) + 1
        a.decision = item.machine .. " / route " .. (item.drum or "beat")
        return
    end
    if a.chart.barrage then
        local pick = item.pattern or B.choose(a, item, level, intensity)
        if item.phase then
            local d = a.director
            if
                (d.style == "camping" or d.style == "edge")
                and (not a.lastAim or t - a.lastAim > balance.aimCooldown)
                and item.impactTime - t > 0.85
            then
                pick = "needle"
            end
            intensity = item.phase.norm
        end
        if not pick then
            return
        end
        local capacity = B.caps[level]
        if item.phase then
            capacity = math.min(balance.caps[level], balance.caps[a.chart.plan.profile.difficulty])
            if item.phase.speed > 1.2 then
                capacity = math.floor(capacity * 0.82)
            end
        end
        local groups = 0
        for _, other in ipairs(a.active) do
            if other.stop >= t then
                groups = groups + 1
                capacity = capacity - #(other.shots or {})
                if (pick == "gate" or pick == "beam") and not other.shots then
                    return
                end
            end
        end
        if
            groups
            >= (
                item.phase and ((a.director.recovery or not item.phase.peak) and 1 or 2)
                or a.director.recovery and 2
                or 3 + level
            )
        then
            return
        end
        a.proposal = item
        local features = a.model and Risk.vector(a, t, pick, level, M.value)
        local risk = features and Risk.predict(a.model, features)
        local e
        if pick == "beam" or pick == "gate" or pick == "tiles" or pick == "flow" or pick == "ring" then
            e = obstacle(a, item, pick, intensity, level)
        else
            e = B.make(a, item, pick, level, intensity, M.value, capacity, risk)
        end
        if e then
            e.features = features
            if item.phase then
                local cue = item
                if pick ~= item.pattern then
                    cue = setmetatable({ motion = "Hunter", pattern = pick }, { __index = item })
                end
                if not Impact.lock(a, e, cue) then
                    return
                end
            end
            if accept(a, item, e) and pick == "needle" then
                a.lastAim = t
            end
        end
        return
    end
    local kind, best, bullets, strong = Director.choose(a, item, level, intensity, M.value)
    local ongoing
    for _, e in ipairs(a.active) do
        if e.stop >= t then
            if ongoing or not strong then
                return
            end
            ongoing = e
        end
    end
    if ongoing then
        bullets = not ongoing.shots
    end
    local function spawn(shoot)
        local actor = shoot and Hunters.types[best]
        local e = actor and Hunters.launch(a, item, best, level, M.value)
            or shoot and Shots.new(a, item, best, level, intensity, M.value)
            or obstacle(a, item, kind, intensity, level)
        if not actor and a.scout then
            e.emitter = { x = a.scout.x, y = a.scout.y }
        end
        return accept(a, item, e)
    end
    if strong and not ongoing then
        -- Keep the learned opening if combined fire would seal it.
        local first = spawn(false)
        if spawn(true) and first then
            a.nextPair = t + 4 / M.value(a.chart, "tempo", t)
        end
    else
        if spawn(bullets) and ongoing then
            a.nextPair = t + 4 / M.value(a.chart, "tempo", t)
        end
    end
end

function M.new(c, start, duration, full, memory, model)
    local finish = c.plan and math.min(c.plan.finish, duration)
        or full and duration
        or math.min(duration, start + 60)
    memory = memory or c.plan and Level.memory(c.plan) or Memory.new(c, start, finish, full)
    if not memory.arranged then
        if c.barrage then
            B.arrange(c, memory, start, finish, M.value)
        else
            Hunters.arrange(c, memory, M.value)
        end
        memory.arranged = true
    end
    memory.levels = memory.levels or Director.levels(c, start, finish, model)
    memory.snapshots = memory.snapshots or {}
    local a = {
        model = model,
        level = Director.level(memory, start),
        score = Score.copy(memory.snapshots[start] or Score.reset()),
        director = { samples = {}, vx = 0, vy = 0, style = "listening" },
        stats = { kinds = {}, rejected = 0, skipped = 0 },
        chart = c,
        time = start,
        from = start,
        finish = finish,
        memory = memory,
        player = { x = 640, y = 360, fx = 0, fy = -1 },
        trail = {},
        hp = c.plan and balance.lives or 5,
        immune = 0,
        index = 1,
        active = {},
        decision = "Listening",
    }
    a.checkpoint = 0
    while memory.checkpoints[a.checkpoint + 1] and memory.checkpoints[a.checkpoint + 1] <= start do
        a.checkpoint = a.checkpoint + 1
    end
    memory.snapshots[start] = Score.copy(a.score)
    while
        a.memory.events[a.index]
        and (
            a.memory.events[a.index].time < start + 0.8
            or a.memory.events[a.index].machine and a.memory.events[a.index].warningTime < start
        )
    do
        a.index = a.index + 1
    end
    return a
end

function M.update(a, at, dx, dy)
    local c = a.chart
    at = math.min(a.finish, at)
    while a.time < at and a.hp > 0 do
        local dt = math.min(1 / 120, at - a.time)
        a.time = a.time + dt
        local t, p = a.time, a.player
        local step = 430 * dt / math.max(1, math.sqrt(dx * dx + dy * dy))
        local inset = c.features.walls and M.value(c, "walls", t) or 0
        p.x = limit(p.x + dx * step, 72 + inset, 1208 - inset)
        p.y = limit(p.y + dy * step, 80 + inset, 640 - inset)
        if dx ~= 0 or dy ~= 0 then
            local k = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
            p.fx, p.fy = dx / k, dy / k
        end
        -- Which way the player runs, so habits can be told apart from chance.
        a.side = dx < -0.3 and "left" or dx > 0.3 and "right" or dx == 0 and dy == 0 and "still" or nil
        if a.side then
            a.moves = a.moves or { left = 0, right = 0, still = 0 }
            a.moves[a.side] = a.moves[a.side] + dt
        end
        local hp = a.hp
        a.level = Director.level(a.memory, t)
        local m = a.memory
        local checkpoint = m.checkpoints[a.checkpoint + 1]
        if checkpoint and t >= checkpoint then
            a.checkpoint = a.checkpoint + 1
            if checkpoint >= a.from then
                m.snapshots[checkpoint] = Score.copy(a.score)
            end
        end
        a.silent = c.rest[1 + math.floor(t * c.fps)]
        -- In a scene a gap in the music freezes everything instead of ending it.
        a.frozen = c.plan and c.plan.scenes and (a.silent or M.value(c, "hush", t) > 0.5)
        Director.observe(a)
        if c.plan and c.plan.events then
            if c.classic then
                Ribbon.update(a, dt, M.value)
            end
            Minions.update(a, M.value, M.shape)
        end
        local item = a.memory.events[a.index]
        if not c.barrage then
            Hunters.track(a, item, dt, M.value)
        end
        while item and (item.warningTime or item.time - 0.95) <= t do
            schedule(a, item)
            a.index = a.index + 1
            item = a.memory.events[a.index]
        end
        for i = #a.active, 1, -1 do
            local e = a.active[i]
            if e.voice and t >= e.time and (not e.born or e.shots[e.born]) then
                Voices.guard(a, e, M.value(c, "flowClock", t))
            end
            if t > e.stop then
                if not e.held then
                    if not e.damaged then
                        a.dodged = (a.dodged or 0) + 1
                    end
                    if not e.machine or e.scored then
                        Score.complete(a.score, e)
                    end
                end
                if e.machine and e.shots then
                    -- Leftovers fade out on screen and can no longer hurt.
                    a.faded = a.faded and t - a.faded.time < 0.1 and a.faded or { time = t }
                    a.faded[#a.faded + 1] = e
                end
                table.remove(a.active, i)
            elseif a.silent and t >= e.time and not a.frozen then
                e.held = e.held or t
            elseif e.held then
                table.remove(a.active, i)
            elseif not a.frozen and t >= e.time and t >= a.immune then
                local h = M.shape(c, e, t, e.machine ~= nil)
                local quick = e.machine and e.shots and not e.swarm and not h.waiting
                local touched
                if quick then
                    touched = Shots.graze(a, e, h)
                else
                    touched = danger(e.kind, h, p.x, p.y, c.plan and c.plan.scenes and not c.classic and Steps.pad or c.barrage and 4 or 7)
                end
                if touched then
                    a.damage = a.damage or {}
                    local source = e.aim and "aimed shots" or e.support and (e.swarm and "swarm" or e.homing and "hunters" or "aimed shots") or e.machine or e.kind
                    a.damage[source] = (a.damage[source] or 0) + 1
                    if a.damage[source] > (a.damage[a.worst] or 0) then
                        a.worst = source
                    end
                    e.damaged = true
                    a.source = source
                    a.struck = { time = t, voice = e.voice or source, x = p.x, y = p.y }
                    local touch = a.touch
                    if touch and touch.time == t then
                        a.struck.x, a.struck.y = touch.x, touch.y
                    end
                    if not Power.absorb(a, M.shape) then
                        a.hp, a.immune = a.hp - 1, t + (c.plan and balance.immunity or 1.5)
                        -- The next strikes stay away for a moment.
                        a.mercy = t + 1.2
                    end
                end
                if e.item and e.item.accent and e.rise and not e.close and not e.damaged and t >= e.time + e.rise then
                    -- Standing right beside a strike is a choice, and it pays.
                    e.close = true
                    if danger(e.kind, h, p.x, p.y, 40) then
                        Score.close(a)
                    end
                end
                if not quick and (e.shots or e.swarm) and not h.waiting then
                    Shots.graze(a, e, h)
                end
            end
        end
        if c.plan and not c.plan.scenes and a.score.flow >= 100 then
            a.score.flow = 0
            a.score.bonus = t + 5
        end
        local clean = m.clean
        Memory.advance(a.memory, t, a.hp < hp)
        if c.plan and c.plan.scenes then
            Power.note(a, a.hp < hp)
            Power.land(a)
            if not c.classic then
                Power.bar(a, a.hp < hp)
                Power.blast(a, M.shape)
            end
            Power.finale(a, M.shape)
        end
        if c.plan and m.clean > clean then
            a.score.points = a.score.points + 250
        end
    end
end
return M
