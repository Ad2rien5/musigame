local balance = require("music_run.balance")
-- Simulation uses the audio clock and a 1152 x 576 field in screen coordinates.
local M = {}
local Level = require("music_run.level")
local Impact = require("music_run.impact")
local Machines = require("music_run.machines")
local Orchestra = require("music_run.orchestra")
local Attacks = require("music_run.attacks")
local Power = require("music_run.power")
local Steps = require("music_run.steps")
local Voices = require("music_run.voices")
local Chamber = require("music_run.chamber")
function M.compile(c, boss, path)
    require("music_run.timeline").attach(c, path)
    require("music_run.themes").attach(c)
    M.prepare(c)
    Level.install(c, M.value, boss)
    return c
end
local Director = require("music_run.director")
local Coach = require("music_run.coach")
local Mind = require("music_run.mind")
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
    -- The light ear tells the voice from the music, at about the levels of the full map.
    local ear = track.ear
    for i = 1, ear and #track.bands or 0 do
        local k = math.min(i, #ear.vocals)
        f.vocals[i], f.other[i], f.drums[i] = 0.87 * ear.vocals[k], 0.85 * ear.other[k], ear.drums[k]
        f.pitch[i] = ear.pitch[k]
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
        ear = ear ~= nil,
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

-- How the beat glows and how fast it goes. A map without a reliable beat follows its attacks.
local function pulse(c)
    local f, beats = c.features, c.beats or {}
    local reliable = (c.regularity or c.confidence or 0) > 0.18 and #beats >= 4
    local j, interval = 0, 0.5
    f.pulse, f.tempo = {}, {}
    for i = 1, #f.energy do
        local t = (i - 1) / c.fps
        while beats[j + 1] and beats[j + 1] <= t do
            j = j + 1
            if j >= 4 then
                interval = limit((beats[j] - beats[j - 3]) / 3, 0.28, 0.84)
            end
        end
        local beat = reliable and j > 0 and math.exp(-12 * (t - beats[j])) or 0
        f.pulse[i] = math.max(beat, M.value(c, "kick", t), M.value(c, "snare", t), M.value(c, "onset", t))
        f.tempo[i] = reliable and limit(0.5 / interval, 0.78, 1.35) or 0.8 + 0.35 * M.value(c, "energy", t)
    end
end

--- The notes of the melody instruments as a curve that jumps up at every note, as high as
-- the note is sure and loud. A note that starts while others still sound is in it, too.
local function played(c)
    local notes, f = c.notes, c.features
    if not notes then
        return
    end
    local list = {}
    for i = 1, #f.energy do
        list[i] = 0
    end
    for k, t in ipairs(notes.times) do
        local at = 1 + math.floor(t * c.fps + 0.5)
        local loud = math.max(M.value(c, "other", t + 0.04), M.value(c, "other", t + 0.1))
        for i, part in ipairs({ 1, 0.5, 0.2 }) do
            local j = at + i - 1
            list[j] = list[j] and math.max(list[j], part * notes.sure[k] * loud)
        end
    end
    f.played = list
end

--- The curves every level needs, whatever map it comes from.
function M.prepare(c)
    pulse(c)
    played(c)
    c.rest = {}
    local clock, beat, flow = { 0 }, 1, { 0.44 }
    for i = 2, #c.features.energy do
        local t = (i - 1) / c.fps
        local beats = c.beats or {}
        while beats[beat + 1] and beats[beat + 1] <= t do
            beat = beat + 1
        end
        local push = c.features.pulse[i]
        if beats[beat] and (c.regularity or c.confidence or 0) > 0.18 then
            local dt = t - beats[beat]
            push = dt >= 0 and limit(1 - dt / 0.21, 0, 1) or 0
        end
        local speed = 0.44
            + 0.27 * (c.features.bass[i] or 0)
            + 0.56 * math.max(push, (c.features.kick or {})[i] or 0)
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
    return c
end

-- One geometry definition for previews, the route filter and contact tests.
function M.shape(c, e, t, forecast)
    if e.shots then
        return Impact.shape(c, e, t, M.value, forecast)
    end
    return Machines.shape(e, t, e.gate and M.value(c, "flowClock", t))
end

--- Whether something touches a circle of `pad` pixels at a place.
function M.danger(_, h, x, y, pad)
    if h.waiting then
        return false
    end
    if h.shots then
        return Shots.danger(h, x, y, pad)
    end
    return Machines.danger(h, x, y, pad)
end

local function schedule(a, item)
    local t = item.time
    if t >= a.finish or t - a.time < 0.3 or M.value(a.chart, "energy", t) < 0.025 then
        return
    end
    if a.broken and item.step and item.step % 2 == 0 and item.scene.index <= a.chart.plan.last.index + 1 then
        -- The song breathes out for one scene after the machine fell apart.
        return
    end
    if item.show and t < (a.mercy or 0) + (a.chart.mode == "easy" and 1 or 0) then
        return
    end
    if Mind.stunned(a, t) and (item.shot == "shape" or item.shot == "guess" or item.shot == "sung") then
        return
    end
    if a.coach then
        item = Coach.apply(a, item)
        if not item then
            return
        end
    end
    for _, e in ipairs(Attacks.make(a, item, M.value)) do
        a.active[#a.active + 1] = e
    end
    a.stats.kinds[item.pattern] = (a.stats.kinds[item.pattern] or 0) + 1
end

function M.new(c, start, duration, memory)
    local finish = math.min(c.plan.finish, duration)
    memory = memory or Level.memory(c.plan)
    memory.snapshots = memory.snapshots or {}
    local a = {
        score = Score.copy(memory.snapshots[start] or Score.reset()),
        director = { samples = {}, vx = 0, vy = 0, style = "listening" },
        stats = { kinds = {}, skipped = 0 },
        chart = c,
        time = start,
        from = start,
        finish = finish,
        memory = memory,
        player = { x = 640, y = 360, fx = 0, fy = -1 },
        hp = balance.lives,
        immune = 0,
        index = 1,
        active = {},
    }
    a.checkpoint = 0
    while memory.checkpoints[a.checkpoint + 1] and memory.checkpoints[a.checkpoint + 1] <= start do
        a.checkpoint = a.checkpoint + 1
    end
    memory.snapshots[start] = Score.copy(a.score)
    while
        a.memory.events[a.index]
        and (a.memory.events[a.index].time < start + 0.8 or a.memory.events[a.index].warningTime < start)
    do
        a.index = a.index + 1
    end
    return a
end

--- The one key of the player, see power.lua.
function M.strike(a)
    return Power.strike(a, M.shape)
end

-- Whoever flies through a gate close to its edge gets power for it.
local function skim(a, e, h)
    local p = a.player
    if h.x > p.x then
        return
    end
    e.passed = true
    local edge = math.min(p.y - h.rects[1][4], h.rects[2][2] - p.y)
    if edge > 0 and edge < balance.duel.edge and not e.damaged and a.time >= a.immune then
        a.score.grazes = a.score.grazes + 1
        Score.graze(a, balance.duel.gate)
        a.spark = a.time
    end
end

function M.update(a, at, dx, dy)
    local c = a.chart
    at = math.min(a.finish, at)
    while a.time < at and a.hp > 0 do
        local dt = math.min(1 / 120, at - a.time)
        a.time = a.time + dt
        local t, p = a.time, a.player
        local step = 430 * dt / math.max(1, math.sqrt(dx * dx + dy * dy))
        local w, h, r = Chamber.at(c.plan, t)
        p.x, p.y = Chamber.hold(w, h, r, p.x + dx * step, p.y + dy * step, 8)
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
        a.frozen = a.silent or M.value(c, "hush", t) > 0.5
        Director.observe(a)
        local item = a.memory.events[a.index]
        while item and item.warningTime <= t do
            schedule(a, item)
            a.index = a.index + 1
            item = a.memory.events[a.index]
        end
        local scene = Orchestra.scene(c.plan, t)
        if a.coach then
            Coach.watch(a, scene)
            Mind.observe(a, scene)
        end
        for i = #a.active, 1, -1 do
            local e = a.active[i]
            if e.voice and t >= e.time and (not e.born or e.shots[e.born]) then
                Voices.guard(a, e, M.value(c, "flowClock", t))
            end
            if t > e.stop then
                if not e.damaged then
                    a.dodged = (a.dodged or 0) + 1
                end
                if e.scored then
                    Score.complete(a.score, e)
                end
                if e.shots then
                    -- Leftovers fade out on screen and can no longer hurt.
                    a.faded = a.faded and t - a.faded.time < 0.1 and a.faded or { time = t }
                    a.faded[#a.faded + 1] = e
                end
                table.remove(a.active, i)
            elseif not a.frozen and t >= e.time and t >= a.immune then
                local shape = M.shape(c, e, t, true)
                local quick = e.shots and not shape.waiting
                local touched
                if e.gate and not e.passed then
                    skim(a, e, shape)
                end
                if quick then
                    touched = Shots.graze(a, e, shape)
                else
                    touched = M.danger(e.kind, shape, p.x, p.y, Steps.pad)
                end
                if touched then
                    a.damage = a.damage or {}
                    local source = e.kind == "trap" and "the trap" or e.machine or e.kind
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
                        a.hp, a.immune = a.hp - 1, t + balance.immunity
                        -- The next strikes stay away for a moment.
                        a.mercy = t + 1.2
                    end
                end
            end
        end
        local clean = m.clean
        Memory.advance(a.memory, t, a.hp < hp)
        Power.note(a, a.hp < hp)
        Power.bar(a, a.hp < hp)
        Power.fill(a, a.hp < hp)
        Power.blast(a, M.shape)
        Power.arrive(a)
        Power.finale(a, M.shape)
        if m.clean > clean then
            a.score.points = a.score.points + 250
        end
    end
end
return M
