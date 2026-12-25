local Arena = require("arena")
local Tracks = require("audio.tracks")
local Lesson = {}
local steps = {
    { "Move", "Use WASD or arrows to reach the mint circle.", 12 },
    { "Escape", "Leave the amber target before it flashes. The target stays where it appeared.", 24 },
    { "Dash", "Press Space to dash through the approaching shots.", 32 },
    { "Rhythm dash", "Dash as the circles meet. Perfect timing near danger triggers a counter.", 51 },
}

function Lesson.close(s)
    local l = s.lesson
    if not l then
        return
    end
    s.track.source:stop()
    s.track, s.lesson, s.arena = l.original, nil, nil
end

--- Start a safe exercise against the same source clock as a scored run.
local function begin(s, index)
    local l, step = s.lesson, steps[index]
    local track = s.track
    track.source:stop()
    l.index, l.start, l.success = index, step[3], nil
    local e = track.events
    local a = Arena.new({
        list = {},
        beats = e.beats,
        bpm = e.bpm,
        tempos = e.tempos,
        levels = e.levels,
        bands = e.bands,
        rests = e.rests,
        sections = e.sections,
        survival = true,
    }, "Normal", false, false)
    s.arena = a
    a.training, a.time = true, l.start
    a:update(l.start)
    track.source:setVolume(s.volume / 100)
    track.source:seek(l.start)
    assert(track.source:play(), "Tutorial audio unavailable")
end

function Lesson.open(s, automatic)
    local track = s.track.id == "cipher" and s.track or Tracks.demo("cipher")
    s.track.source:stop()
    s.lesson = { original = s.track, automatic = automatic }
    s.track, s.state = track, "tutorial"
    begin(s, 1)
end

function Lesson.next(s)
    if s.lesson.index == #steps then
        return true
    end
    begin(s, s.lesson.index + 1)
end

local function targets(a)
    local p, shots = a.player, {}
    for i = 1, 8 do
        local u, v = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
        shots[i] = { x = p.x + 92 * u, y = p.y + 92 * v, vx = -38 * u, vy = -38 * v, size = 7 }
    end
    a.groups = {
        {
            event = {},
            pattern = "burst",
            start = a.time,
            stop = a.time + 1.6,
            manager = {
                enemys = shots,
            },
        },
    }
end

function Lesson.update(s)
    local a, l = s.arena, s.lesson
    local source = s.track.source
    assert(source:isPlaying(), "Tutorial audio interrupted")
    a:update(source:tell("seconds"))
    local i, p = l.index, a.player
    if l.success then
        if a.time - l.success >= 0.9 then
            return Lesson.next(s)
        end
        return
    end
    if i == 2 then
        if not a.zone then
            a.zone = { x = p.x, y = p.y, radius = 116, start = a.time + 1.3, stop = a.time + 1.58 }
        elseif a.time >= a.zone.start then
            a.zone.spent = true
            if (p.x - a.zone.x) ^ 2 + (p.y - a.zone.y) ^ 2 > 122 ^ 2 then
                l.success = a.time
            end
            if a.time > a.zone.stop then
                a.zone = nil
            end
        end
    elseif i >= 3 and not a.groups[1] then
        targets(a)
    end
    if
        i == 1 and (p.x - 1075) ^ 2 + (p.y - 450) ^ 2 < 56 ^ 2
        or i == 3 and a.dashes > 0
        or i == 4 and a.flash
    then
        l.success = a.time
    end
    if not l.success and a.time - l.start >= 14 then
        begin(s, i)
    end
end

function Lesson.draw(s)
    local l, g = s.lesson, love.graphics
    local label = require("front.menu").label
    local mint = { 0.33, 0.96, 0.85 }
    if l.index == 1 then
        g.setColor(mint)
        g.circle("line", 860, 360, 45)
        label(14, "GO", 810, 352, mint, 100)
    end
    g.setColor(0.035, 0.045, 0.105, 0.94)
    g.rectangle("fill", 160, 493, 960, 110, 14)
    label(19, string.format("%02d / 04     %s", l.index, steps[l.index][1]), 160, 506, mint, 960)
    label(16, l.success and "Nice escape!" or steps[l.index][2], 160, 539, nil, 960)
    label(14, "Enter   Skip step      /      Esc   Exit training", 160, 573, { 0.7, 0.72, 0.88 }, 960)
end
return Lesson
