local balance = require("music_run.balance")
local Groove = require("music_run.groove")
local Machines = require("music_run.machines")
local Mind = require("music_run.mind")
local Phrase = require("music_run.phrase")
local Sheet = require("music_run.sheet")
local Signature = require("music_run.signature")
local Steps = require("music_run.steps")
local Themes = require("music_run.themes")
local Voice = require("music_run.voice")
local Voices = require("music_run.voices")
-- A song is a fight against one machine. Every scene is a pattern of bullets
-- with a name: one shape that fills the room and one guess where the player goes.
-- A big strike ends the scene, and now and then a quiet idea gives a rest.
local S = {}
local pi, floor, ceil, max, min, abs = math.pi, math.floor, math.ceil, math.max, math.min, math.abs
local sin, cos = math.sin, math.cos

S.ideas = { "drumkit", "equalizer", "turntable", "strings", "lasers", "rush", "cover", "spot" }
-- The instrument every pattern plays. A song without a voice uses its melody.
S.leads = {
    drumkit = "drums",
    equalizer = "bass",
    turntable = "vocals",
    strings = "other",
    lasers = "vocals",
    rush = "other",
}
-- The drop: how long after a gate the next column follows, and how much wider than
-- in a pattern its shots stand.
S.clear, S.lane = 0.55, 1.4
-- How far one wave of a known machine flies before the next may follow.
S.pace = 150
-- Half the opening of a gate, from one to five stars.
S.opening = { 105, 95, 78, 74, 65 }
local special = { rush = true, cover = true, spot = true }
-- Some ideas need more time between two strikes than others.
local slow = { cover = 1.75, spot = 1.45, rush = 1.1 }

-- ---------------------------------------------------------------- Casting

--- How well the sound of a scene fits every idea. Centre and spread come from
-- 32 varied recordings and only level the scales.
local function taste(c, scene, before, v)
    local z, n = { drums = 0, bass = 0, vocals = 0, other = 0, hat = 0 }, 0
    for t = scene.time, scene.stop, 0.2 do
        n = n + 1
        for key in pairs(z) do
            z[key] = z[key] + v(c, key, t)
        end
    end
    local sum = z.drums + z.bass + z.vocals + z.other + z.hat + 1e-6
    local d, b, s, o, h = z.drums / sum, z.bass / sum, z.vocals / sum, z.other / sum, z.hat / sum
    local rise = before and scene.heat - before.heat or 0
    return {
        drumkit = (d - 0.166) / 0.053,
        equalizer = (b - 0.25) / 0.069,
        turntable = (s + 0.5 * o - 0.387) / 0.086,
        strings = (o - 0.308) / 0.089,
        lasers = (0.5 * s + 3 * h - 0.247) / 0.039,
        rush = 0.5 + 9 * rise,
        cover = (d + 0.6 * b - 0.316) / 0.045 - 3 * max(0, 0.35 - scene.heat),
        spot = (s - 0.233) / 0.088 + 4 * (0.4 - scene.heat),
    }
end

--- Give every scene an idea. The chorus keeps its own, no idea follows itself,
-- and one that was just used waits until the others had their turn. At most
-- every sixth piece of the song is a rest from the bullets, with room around it for whole
-- attacks. `settled` keeps the rests that were found and only casts the rest again.
function S.cast(c, plan, v, settled)
    local used, chorus, rests = {}, {}, 0
    for i, scene in ipairs(plan.scenes) do
        local before = plan.scenes[i - 1]
        local loud = scene.style.name == "chorus"
        local fits, best, score = taste(c, scene, before, v), nil, nil
        for _, idea in ipairs(S.ideas) do
            local x = max(-1.5, min(1.5, fits[idea])) - 1.7 * (used[idea] or 0)
            local free = not before or before.machine ~= idea
            if settled and scene.special then
                free = idea == scene.special
            elseif special[idea] then
                local early = plan.scenes[i - 2]
                free = free
                    and not settled
                    and i > 2
                    and i < #plan.scenes - 1
                    and not early.special
                    and #scene.bars >= 3
                    and (used[idea] or 0) < 1 + floor(#plan.scenes / 12)
                    and not before.special
                -- Shots have to be in the air when the player strikes back, and the
                -- song signs right after that.
                free = free and not plan.scenes[i + 1].blast and not scene.blast
                free = free and 6 * (rests + 1) <= #plan.scenes + 2 and scene ~= plan.climax
                free = free and (idea == "rush" or not loud) and not (idea == "spot" and scene.heat > 0.75)
            elseif loud then
                -- A long chorus takes turns between two patterns of its own.
                x = x + (chorus[idea] and 20 or 0)
            elseif chorus[idea] then
                x = x - 2.5
            end
            if free and (not best or x > score) then
                best, score = idea, x
            end
        end
        used[best] = (used[best] or 0) + 1
        rests = rests + (special[best] and 1 or 0)
        if loud and not special[best] then
            chorus[best] = true
        end
        scene.machine, scene.visit = best, used[best]
        scene.special = special[best] and best or nil
    end
end

--- A song with attacks of its own plays them in nearly all scenes: two take turns in the
-- verses, one owns the chorus, and two play together at the peak. One of the known
-- machines is its guest. Rests stay where they are.
function S.arrange(plan)
    -- Both machines come together once, in the last hot scene.
    local final = plan.climax
    for _, scene in ipairs(plan.scenes) do
        local hot = scene.index > plan.climax.index and scene.heat >= 0.85 * plan.climax.heat
        final = hot and not scene.special and scene or final
    end
    plan.last = final
    local themes = plan.themes
    if not themes then
        return
    end
    local count, guest, before = {}, 0, nil
    local all = 0
    for _, scene in ipairs(plan.scenes) do
        if not scene.special then
            local loud, pick = scene.style.name == "chorus", nil
            if scene == final and scene.index > 1 then
                pick = "duet"
            elseif loud then
                pick = before ~= "chorus" and "chorus" or "main"
            elseif guest < 1 and all > 2 and before ~= "duet" then
                -- One known machine visits, once per song.
                guest = 1
            else
                -- Verses take turns between the main theme and the one of the parts in between.
                local more = (count.main or 0) > (count.bridge or 0)
                pick = before == "main" and "bridge"
                    or before == "bridge" and "main"
                    or more and "bridge"
                    or "main"
            end
            all = all + 1
            local key = pick
            if pick then
                scene.machine = "own"
                scene.theme = pick
            else
                key = plan.cast[1]
                scene.machine, scene.theme = key, nil
            end
            count[key] = (count[key] or 0) + 1
            scene.visit, before = count[key], key
        end
    end
end

--- A song is told in acts. It introduces itself with the plain pattern and nothing
-- else, it grows, and after every peak there is room to breathe.
function S.acts(plan)
    local peak, breath = false, 0
    for i, scene in ipairs(plan.scenes) do
        local loud = scene.style.name == "chorus" or scene.special == "rush"
        scene.act = i == 1 and "meet" or loud and "peak" or "grow"
        if not loud and peak and i < #plan.scenes and scene ~= plan.climax and not scene.blast then
            scene.act, breath = "breathe", breath + 1
        end
        peak = loud
    end
    return breath
end
-- What an act does to the pattern: the space between shots, the time between waves
-- whether the big strike rests and whether the machine makes no guess at first.
local acts = {
    meet = { gap = 1.12, wait = 1, alone = true, silent = true },
    grow = { gap = 1, wait = 1 },
    peak = { gap = 1, wait = 1 },
    breathe = { gap = 1.15, wait = 1.2, alone = true },
}

--- The theme of one wave. At the peak the chorus plays on as everybody knows it, and one
-- wave of every phrase is `added` by the main theme.
local function theme(plan, scene, added)
    local name = scene.theme
    if name == "duet" then
        name = added and "main" or "chorus"
    end
    return plan.themes[name]
end

-- ---------------------------------------------------------------- Timing

--- The moments a scene plays: the same places of every bar, if they sound.
local function moments(c, scene, v, space, from, to, only)
    local list, last, g = {}, -9, scene.groove
    local hits = {}
    for _, h in ipairs(g.hits) do
        hits[#hits + 1] = (not only or h.voice == only) and h or nil
    end
    g = { hits = hits }
    local function add(t, voice)
        if
            t >= from
            and t < to
            and t - last >= space - 0.03
            and v(c, "hush", t + 0.05) < 0.1
            and Steps.heard(c, t, v)
        then
            list[#list + 1], last = { time = t, voice = voice }, t
            return true
        end
    end
    for _, bar in ipairs(scene.bars) do
        local any, grid = false, Groove.grid(bar)
        for _, h in ipairs(Groove.pick(g, bar, 16, space - 0.03)) do
            any = add(grid[h.slot], h.voice) or any
        end
        -- Where the pattern falls silent, a beat that still sounds takes over.
        for i, t in ipairs(any and {} or bar.beats) do
            if not only or i % 2 == 0 then
                add(t, only or "kick")
            end
        end
    end
    return list
end

--- The waves of a pattern leave on the steps of the song, because that is when all
-- shots move. A step with a drum sends a full wave and a softer one a thin wave,
-- so the pattern shows the rhythm of the song. Silence sends nothing.
local function flow(c, plan, _, v, space, from, to)
    local list, last, strong = {}, -9, 0
    local function add(t, soft)
        if
            t >= from
            and t < to
            and t - last >= space - 0.05
            and v(c, "hush", t + 0.05) < 0.1
            and v(c, "energy", t) > 0.03
            and (soft or Steps.heard(c, t, v))
        then
            local loud = 0
            for k = -1, 1 do
                for _, key in ipairs({ "kick", "snare" }) do
                    local x = v(c, key, t + 0.04 * k)
                    loud = x - v(c, key, t + 0.04 * k - 0.1) > 0.05 and max(loud, x) or loud
                end
            end
            list[#list + 1], last = { time = t, thin = loud < 0.2 }, t
            strong = strong + (loud < 0.2 and 0 or 1)
        end
    end
    local steps = plan.steps or plan.beats
    for i, t in ipairs(steps) do
        local long = (steps[i + 1] or t) - t
        -- Where the beats are lost, the flow goes on in the tempo of the song.
        local parts = max(1, floor(long / plan.unit + 0.5))
        for k = 0, parts - 1 do
            add(t + long * k / parts, t - last > 1.9 * max(space, plan.beat) or parts > 1)
        end
    end
    -- A song without drums has no strong steps. Then every wave is a full one.
    for _, h in ipairs(list) do
        h.thin = h.thin and 4 * strong > #list
    end
    return list
end

--- The waves follow the notes of the instrument that owns the scene, and they keep
-- their distance on the clock that moves the shots. Of all ways to do that, the
-- one that plays the most notes wins. Where the instrument rests, soft beats go on:
-- close together in a chorus, with more air in a verse so the part is easy to hear.
local function follow(c, plan, scene, v, beats, space, from, to, key)
    local list, best = {}, nil
    for _, n in ipairs(key and Groove.part(c, plan, scene, v, key) or {}) do
        if n.time >= from and n.time < to and v(c, "hush", n.time + 0.05) < 0.1 then
            -- The best sum up to every note, with it as the last one.
            local h = { time = n.time, power = n.weight, sum = 0, at = v(c, "flowClock", n.time) }
            for _, x in ipairs(list) do
                if h.at - x.at >= 0.85 * space and x.sum > h.sum then
                    h.sum, h.last = x.sum, x
                end
            end
            h.sum = h.sum + 0.5 + h.power
            list[#list + 1] = h
            best = (not best or h.sum > best.sum) and h or best
        end
    end
    local waves, full = {}, 0
    local rest = scene.style.name == "chorus" and 0.95 or 1.25
    while best do
        waves[#waves + 1], best = best, best.last
    end
    if #waves < 3 then
        return nil
    end
    table.sort(waves, function(a, b)
        return a.power > b.power or a.power == b.power and a.time < b.time
    end)
    for _, h in ipairs(beats) do
        full = full + (h.thin and 0 or 1)
        local free, at = true, v(c, "flowClock", h.time)
        for _, x in ipairs(waves) do
            free = free and abs(x.at - at) >= rest * space
        end
        waves[#waves + 1] = free and { time = h.time, at = at } or nil
    end
    -- The strongest notes send full waves, as large a part of them as before.
    for i, h in ipairs(waves) do
        h.thin = i > full * #waves / #beats
    end
    table.sort(waves, function(a, b)
        return a.time < b.time
    end)
    scene.lead = key
    return waves
end

--- The instrument of the scene, or the next one that plays enough notes. Only when
-- nobody does, the waves keep to the beat.
local function play(c, plan, scene, v, beats, space, from, to)
    local key = scene.theme and theme(plan, scene).lead or S.leads[scene.machine]
    key = Groove.lead(c, scene, key, v)
    local list = key and follow(c, plan, scene, v, beats, space, from, to, key)
    -- A quick estimate without an ear knows no instruments at all.
    for _, other in ipairs((key or not c.basic or c.ear) and { "drums", "other", "bass", "vocals" } or {}) do
        if not list and other ~= key then
            list = follow(c, plan, scene, v, beats, space, from, to, other)
        end
    end
    return list or beats
end

--- The moment when the clock that moves the shots reaches a value.
local function when(c, clock, t)
    local list = c.features.flowClock
    local i = max(1, floor(t * c.fps))
    while list[i + 1] and list[i + 1] < clock do
        i = i + 1
    end
    local gain = (list[i + 1] or clock) - list[i]
    return (i - 1 + (gain > 0 and min(1, max(0, (clock - list[i]) / gain)) or 0)) / c.fps
end

--- Nobody flies through the drop in a straight line. Every opening lies beyond the
-- one before it, up when the melody rises and down when it falls, and never
-- further than the ship can follow with ease.
function S.steer(c, gates, mode, v)
    local last
    for _, q in ipairs(gates) do
        local room = S.opening[q.star] * balance.modes[c.mode or "normal"].room / (c.personal or 1) ^ 0.5
        local lo, hi = 72 + room, 648 - room
        if not last then
            -- The first one is near the middle if the next still fits beside it.
            local side = v(c, "pitch", q.arrive) > 0.5 and -1 or 1
            q.y = 360 + side * max(0, min(hi - 360, 2 * room + 20 - (hi - 360)))
        else
            local rise = v(c, "pitch", q.arrive) - v(c, "pitch", last.arrive)
            local side = rise > 0 and -1 or 1
            local far = min(2 * room + 20, mode.steer * 430 * (q.arrive - last.arrive))
            local u = last.y + side * far
            if u < lo or u > hi then
                -- No room on this side. The other one is always wide enough or the wider.
                local other = last.y - side * far
                u = (other >= lo and other <= hi) and other or last.y < 360 and hi or lo
            end
            q.y = max(last.y - far, min(last.y + far, u))
        end
        q.room, last = room, q
    end
end

--- Between the gates of the drop the melody flies along, one column per note. Like
-- a gate it reaches the player on its beat. It leaves after the gate before it and
-- before the next one, so the two never meet on the way.
local function stream(c, plan, scene, v, gates, mode, emit)
    local first = gates[1]
    if not first then
        return
    end
    local to = scene.clear - 0.2
    local beats = flow(c, plan, scene, v, plan.unit, first.arrive, to)
    local function clock(t)
        return v(c, "flowClock", t)
    end
    local count, since = 0, nil
    for _, h in ipairs(play(c, plan, scene, v, beats, plan.unit, first.arrive, to)) do
        local a, b = first, nil
        for _, q in ipairs(gates) do
            if q.arrive <= h.time then
                a = q
            else
                b = b or q
            end
        end
        local at, land, start = clock(h.time), clock(a.arrive), clock(a.time)
        local free = at - land > S.clear and (not b or clock(b.arrive) - at > S.clear)
        count = a == since and count + 1 or 0
        since = a
        if free then
            local u = b and (at - land) / (clock(b.arrive) - land)
            local leave = b and start + u * (clock(b.time) - start) or at - (land - start)
            local t = when(c, leave, a.time)
            emit({
                shot = "stream",
                arrive = h.time,
                impactTime = h.time,
                speed = 870 / max(0.2, at - clock(t)),
                gap = S.lane * mode.gap,
                row = a.y + (count % 2) * 0.5 * S.lane * mode.gap,
                -- First only a few notes, later whole columns.
                thin = h.time < scene.time + 0.36 * (scene.stop - scene.time),
                train = h.time > scene.time + 0.66 * (scene.stop - scene.time) and 3 or nil,
            }, t, 0.9)
        end
    end
end

--- How fast the shots of a scene fly and how far apart they stand. A chorus is
-- faster and fuller than a verse, the more so the more the song itself makes of it.
local function tune(scene, mode, force, sheet)
    local u = (scene.star - 1) / 4
    local loud = scene.style.name == "chorus"
    local story = balance.story[loud and "chorus" or "verse"]
    local far = 1 + (loud and -1 or 1) * balance.story.contrast * sheet.contrast
    local speed = mode.speed[1] + (mode.speed[2] - mode.speed[1]) * (0.6 * u + 0.4 * scene.heat)
    local gap = mode.gap * (1.12 - 0.12 * u)
    -- The attacks of a song are balanced on Normal, so Hell needs an easing of its own.
    local own = scene.theme and mode.own or { 1, 1 }
    -- What the balance of this song says: closer first, and a little faster.
    return story[1] * speed * own[1] * force ^ 0.4,
        max(mode.least, min(240, far * story[2] * gap * own[2] / force))
end

--- A scene tells its pattern in parts of whole phrases, and most of them are heard
-- twice. First comes the plain one. At the border of a part exactly one thing is added.
-- A verse that comes back starts with the first turn, a chorus with the plain phrase
-- everybody knows by now.
local function course(scene, count, bars)
    local parts, back = {}, scene.visit > 1 and scene.style.name ~= "chorus" and 1 or 0
    local whole = max(1, floor(count / bars))
    local n = whole >= 8 and back == 0 and 4 or whole >= 5 and 3 or whole >= 3 and 2 or 1
    for i = 1, n do
        local bar = scene.bars[ceil((i - 1) * whole / n) * bars + 1]
        parts[i] = { time = bar.time, level = i + back }
    end
    return parts
end

--- The great moment of a song, once, at its peak: the machine falls silent and the song
-- plays the figures of its own melody from the middle of the room, on its bars.
function S.moment(scene, stop, rule, sounds)
    local times, last = {}, -9
    -- The phrase has to be known before it makes room.
    local parts = scene.parts
    local since = #parts > 1 and parts[min(3, #parts)].time or scene.bars[ceil(#scene.bars / 2)].time
    for _, bar in ipairs(scene.bars) do
        -- Slow bars carry two of them.
        local half = bar.stop - bar.time > 2 * rule.space - 0.4 and bar.beats[floor(#bar.beats / 2) + 1]
        for _, t in ipairs({ bar.time, half or nil }) do
            local fits = t >= since - 0.05 and t < stop - rule.after and #times < rule.count
            if fits and t - last >= rule.space - 0.2 and sounds(t) then
                times[#times + 1], last = t, t
            end
        end
    end
    return #times > 1 and { from = times[1], to = last + rule.space, times = times, scene = scene } or nil
end

--- The hottest scene that is long enough for the great moment.
local function hottest(plan)
    local best
    for _, s in ipairs(plan.scenes) do
        local free = not s.special and not acts[s.act or "grow"].alone and #s.bars > 5
        if free and s.stop - s.time >= balance.scene.least and (not best or s.heat > best.heat) then
            best = s
        end
    end
    return best
end

--- The lines of a scene that the machine sings, in pieces that leave out what is not
-- `free`. In a chorus only long notes are left.
local function lines(c, scene, from, stop, free)
    local list = {}
    for _, line in ipairs((scene.tune and Voice.tune(c) or Voice.read(c)).lines) do
        local piece
        for _, n in ipairs(line.time < stop and line.stop > from and line.notes or {}) do
            local long = n.stop - n.time >= Voice.held
            if
                n.time >= from
                and n.stop <= stop
                and (long or scene.sung == "all")
                and free(n.time, n.stop)
            then
                piece = piece or {}
                piece[#piece + 1] = n
            elseif piece then
                list[#list + 1], piece = piece, nil
            end
        end
        list[#list + 1] = piece
    end
    return list
end

function S.compose(c, plan, v, only)
    -- A single scene on trial plays without it.
    local heart = not only and hottest(plan) or nil
    plan.moment, plan.phrases = nil, {}
    local mode, events = balance.show[c.mode or "normal"], {}
    local unit, signs = plan.unit, 0
    local sheet = Sheet.read(c, plan, only or plan.scenes, v)
    local force = plan.themes and plan.themes.tune and plan.themes.tune[c.mode or "normal"] or 1
    force = force * (c.personal or 1)
    if plan.signature.family == "wheel" then
        Signature.thin(plan.signature, (1.12 * balance.story.verse[2] * mode.gap + 2 * S.core) / 250)
    end
    -- Scenes with the same attack say the same phrase.
    local kin = {}
    for _, scene in ipairs(only or plan.scenes) do
        local key = scene.theme == "duet" and "chorus" or scene.theme or scene.machine
        kin[key] = kin[key] or {}
        table.insert(kin[key], scene)
    end
    for _, scene in ipairs(only or plan.scenes) do
        local idea, star = scene.machine, scene.star
        local chorus, step = scene.style.name == "chorus", 0
        scene.shapes, scene.guesses = {}, 0
        local calm = (1 + 0.35 * (1 - scene.heat)) * mode.ease[star]
        local function emit(q, t, warn)
            step = step + 1
            q.machine, q.scene, q.phase, q.star, q.step = idea, scene, scene.phase, star, q.step or step
            q.time, q.launchTime, q.impactTime, q.warningTime = t, t, q.impactTime or t, t - warn
            q.force, q.pattern, q.show = scene.heat, idea, true
            events[#events + 1] = q
            if q.shot == "shape" then
                scene.shapes[#scene.shapes + 1] = q
            end
        end
        local after = plan.scenes[scene.index + 1]
        local to = min(scene.stop - 0.4, plan.finish - 0.6)
        if scene.special then
            local space = mode.pause * calm * slow[idea] / (c.personal or 1) ^ 0.5
            local from = scene.time + mode.warn
            if idea == "rush" then
                local gates = {}
                for _, h in ipairs(moments(c, scene, v, space, scene.time + mode.flight, scene.clear - 0.2)) do
                    local start
                    for _, t in ipairs(plan.steps or plan.beats) do
                        start = t >= scene.time - 0.01 and t <= h.time - mode.flight and t or start
                    end
                    if start and h.time - start < mode.flight + 1 then
                        emit({
                            arrive = h.time,
                            impactTime = h.time,
                        }, start, 0.9)
                        gates[#gates + 1] = events[#events]
                    end
                end
                S.steer(c, gates, mode, v)
                stream(c, plan, scene, v, gates, mode, emit)
            else
                for _, h in ipairs(moments(c, scene, v, space, from, to)) do
                    emit({ drum = h.voice, impactTime = h.time }, h.time, min(mode.warn, h.time - scene.time))
                end
            end
        else
            local rise, along =
                balance.story.rise, (scene.time - plan.start) / max(1, plan.finish - plan.start)
            local speed, gap = tune(scene, mode, force * (rise[1] + (rise[2] - rise[1]) * along), sheet)
            local act = acts[scene.act or "grow"]
            gap = act.gap * gap
            local from, last = scene.time - 0.01, scene.bars[#scene.bars]
            -- The last bar belongs to the big strike, or to the shots that are about
            -- to be blown away.
            local strike
            for _, h in
                ipairs(
                    #scene.bars > 2
                            and not act.alone
                            and idea ~= "lasers"
                            and not (after and after.blast)
                            and moments(c, scene, v, 0.3, last.time + 0.2, to)
                        or {}
                )
            do
                strike = strike or h
            end
            local stop = strike and strike.time - 0.55 * mode.warn
                or after and after.special and to - 0.8
                or after and after.blast and scene.stop
                or to
            -- The ways through lead along the flight, so waves may follow closer
            -- than the shots stand side by side.
            local wait = unit * max(1, ceil(mode.rows * gap / speed / unit - 0.4))
            if idea == "turntable" then
                wait = unit
            end
            if scene.theme then
                -- The peak keeps the rhythm of the chorus.
                local every, far = theme(plan, scene).every, Themes.pace(theme(plan, scene))
                -- The harder a song is fitted, the more of its notes send a wave.
                far = far / max(1, force) ^ 0.7
                wait = unit * max(force > 1.1 and 1 or min(2, every), ceil(far / speed / unit - 0.3))
            elseif idea ~= "turntable" then
                -- Lines need air between them, or they melt into single dots.
                wait = unit * max(wait / unit, ceil(S.pace / speed / unit - 0.3))
            end
            local slower = act.wait * (scene.sung == "all" and balance.sung.wait or 1)
            wait = unit * max(1, floor(slower * wait / unit / (c.personal or 1) + 0.5))
            local key = scene.theme == "duet" and "chorus" or scene.theme or idea
            local lead = scene.theme and theme(plan, scene).lead or S.leads[idea]
            local phrase = Phrase.read(c, plan, kin[key], key, lead, wait, v)
            scene.phrase = phrase
            scene.parts = course(scene, #scene.bars - (strike and 1 or 0), phrase.bars)
            -- A long scene has a big strike in its middle as well. It ends the first half.
            local middle
            local big = #scene.bars > 5 and not act.alone and idea ~= "lasers"
            if big and scene.stop - scene.time >= balance.scene.least and #scene.parts > 1 then
                local turn = scene.parts[min(3, #scene.parts)].time
                for _, bar in ipairs(scene.bars) do
                    if math.abs(bar.stop - turn) < 0.05 then
                        middle = moments(c, scene, v, 0.3, bar.time + 0.2, bar.stop - 0.2)[1]
                    end
                end
            end
            if scene.blast then
                -- After every blow the song signs with the figure of its own melody.
                for _, t in ipairs(plan.steps or plan.beats) do
                    if t > scene.time + 0.35 and Steps.heard(c, t, v) then
                        if t < min(scene.time + 2.5, stop - 2) then
                            signs = signs + 1
                            emit({
                                shot = "sign",
                                step = signs,
                                speed = balance.story.sign * speed,
                                gap = gap,
                                debut = signs == 1,
                            }, t, 0.9)
                            from = t + 2.6 * plan.beat
                        end
                        break
                    end
                end
            end
            local list = Phrase.write(c, plan, scene, phrase, wait, not mode.soft, from, stop, v)
            if middle then
                -- The pattern holds its breath around the strike.
                local kept = {}
                for _, h in ipairs(list) do
                    local near = h.time > middle.time - 0.55 * mode.warn and h.time < middle.time + 0.2
                    kept[#kept + 1] = not near and h or nil
                end
                list = kept
            end
            local part, reached, final = 1, 9, 0
            for _, h in ipairs(list) do
                final = max(final, h.step)
            end
            for _, h in ipairs(list) do
                local turned = false
                while scene.parts[part + 1] and scene.parts[part + 1].time <= h.time + 0.05 do
                    part, turned = part + 1, true
                end
                local level = scene.act == "meet" and part == 1 and 1
                    or min(act.alone and (part > 2 and 3 or 2) or 4, scene.parts[part].level)
                emit({
                    shot = "shape",
                    unit = unit,
                    step = h.step,
                    sway = h.sway,
                    long = phrase.long,
                    thin = h.thin and level < 4,
                    speed = speed,
                    gap = gap,
                    level = level,
                    -- A calm act may hold the pattern back, then nothing turns.
                    turned = turned and level > reached,
                    theme = scene.theme and theme(plan, scene, h.step == final),
                    curve = 1.3 - 0.55 * sheet.hard,
                }, h.time, 0.9)
                reached = level
            end
            -- Before a chorus the verse already plays one wave of it.
            local hint = after and scene.theme and scene.theme ~= "chorus" and scene.theme ~= "duet"
            if hint and (after.theme == "chorus" or after.theme == "duet") then
                for i = #scene.shapes, 2, -1 do
                    local q = scene.shapes[i]
                    if q.time <= stop - 1.6 then
                        q.theme, q.hint, q.turned, q.thin = plan.themes.chorus, true, true, false
                        break
                    end
                end
            end
            for _, q in ipairs(scene.shapes) do
                Themes.place(q, mode, plan)
            end
            local moment = scene == heart
                and S.moment(scene, stop, balance.moment, function(t)
                    return v(c, "hush", t + 0.05) < 0.1
                end)
            if moment then
                plan.moment = moment
                -- The pattern makes room for it and comes back when it is over.
                for i = #events, 1, -1 do
                    local q = events[i]
                    local inside = q.scene == scene and q.time > moment.from - 1.2 and q.time < moment.to
                    if q.shot == "shape" and inside then
                        table.remove(events, i)
                    end
                end
                for i = #scene.shapes, 1, -1 do
                    local t = scene.shapes[i].time
                    if t > moment.from - 1.2 and t < moment.to then
                        table.remove(scene.shapes, i)
                    end
                end
                for k, t in ipairs(moment.times) do
                    emit({
                        shot = "sign",
                        moment = k,
                        step = k,
                        family = k % 2 == 0 and plan.signature.second ~= "wheel" and plan.signature.second
                            or nil,
                        speed = balance.story.sign * speed,
                        gap = gap,
                    }, t, 0.9)
                end
            end
            local function snares(space, later)
                return moments(
                    c,
                    scene,
                    v,
                    max(unit, space),
                    max(from, scene.time + later),
                    stop - 0.3,
                    "snare"
                )
            end
            -- Never more than two dangers at once: the pattern and one accent. So the machine
            -- guesses while no beams burn and long before the big strike is called.
            local ahead = Mind.lead(plan)
            -- The opening shows its pattern first. The machine guesses from its second half on.
            local second = scene.parts[min(3, #scene.parts)]
            local quiet = act.silent and (#scene.parts > 1 and second.time or scene.stop) - scene.time or 0
            local often = mode.guess * (scene.sung == "all" and balance.sung.calm or 1)
            for _, h in ipairs(snares(often * plan.beat, quiet + ahead + 0.3)) do
                local free = not strike or h.time < strike.time - mode.warn - 0.6
                free = free
                    and not (
                        middle
                        and h.time > middle.time - mode.warn - 0.6
                        and h.time < middle.time + ahead + 0.5
                    )
                free = free and not (moment and h.time > moment.from - 1.2 and h.time < moment.to + ahead)
                for i, bar in ipairs(idea == "lasers" and scene.bars or {}) do
                    -- Beams burn for two bars and rest for one.
                    local rests = (i - (scene.blast and 2 or 1)) % 3 == 2
                    free = free and (rests or h.time < bar.time or h.time >= bar.stop)
                end
                if free then
                    scene.guesses = scene.guesses + 1
                    emit({ shot = "guess", step = scene.guesses }, h.time, ahead)
                end
            end
            if scene.sung then
                -- The voice waits until the pattern was shown, and it never sings over a strike,
                -- the great moment or a guess that closes.
                local near = balance.sung.near
                local start = scene.act == "meet" and #scene.parts > 1 and scene.parts[2].time or from
                local function free(t, till)
                    for k = 1, 2 do
                        local hit = k == 1 and strike or k == 2 and middle
                        if hit and till > hit.time - near * mode.warn and t < hit.time + 0.3 then
                            return false
                        end
                    end
                    if moment and till > moment.from - 1.2 and t < moment.to then
                        return false
                    end
                    for i = #events, 1, -1 do
                        local q = events[i]
                        if
                            q.scene == scene
                            and q.shot == "guess"
                            and t < q.time + 0.2
                            and till > q.time - 0.35
                        then
                            return false
                        end
                    end
                    return true
                end
                for i, notes in ipairs(lines(c, scene, start, stop, free)) do
                    emit({
                        shot = "sung",
                        step = i,
                        notes = notes,
                        speed = balance.sung.speed * speed,
                        gap = gap,
                    }, notes[1].time, 0.9)
                end
            end
            if idea == "lasers" then
                -- Two beams split the room for two bars, then they rest for one. After a blow
                -- the figure of the song has the first bar for itself.
                for b = scene.blast and 2 or 1, #scene.bars, 3 do
                    local at = b == 1 and scene.bars[1].beats[3] or scene.bars[b].time
                    local stay = (scene.bars[b + 1] or scene.bars[b]).stop - 0.3 - (at or 0)
                    if at and stay > 1.2 and Steps.heard(c, at, v) then
                        emit(
                            { beam = true, step = b, hold = min(stay, scene.stop - 0.4 - at) },
                            at,
                            min(mode.warn, max(0.95, at - scene.time + 0.5))
                        )
                    end
                end
            end
            for k = 1, 2 do
                local hit = k == 1 and strike or k == 2 and middle
                if hit then
                    emit({
                        drum = hit.voice,
                        impactTime = hit.time,
                        step = scene.index + (chorus and 1 or 0) + k - 1,
                    }, hit.time - Steps.rise, mode.warn)
                end
            end
        end
    end
    table.sort(events, function(a, b)
        if a.warningTime ~= b.warningTime then
            return a.warningTime < b.warningTime
        end
        return a.time < b.time
    end)
    return events
end

-- ---------------------------------------------------------------- Bullets

-- Every wave starts where the one before it was, pushed a little to the side by
-- the melody. So the ways through move slowly, and they move with the song:
-- `lead` is how far it has pushed so far, in pixels. The level of a wave says
-- which part of the scene it belongs to, see `course`.
local waves = {}
S.waves = waves
local function odd(q, n)
    return floor((q.step - 1) / (n or 1)) % 2 == 1
end
-- Three shots make one stroke, so the eye sees a line. A thin wave leaves every
-- other stroke out.
local stroke = Themes.stroke
local function quiet(q, i)
    return q.thin and (i + q.step) % 2 == 0
end
local function train(e, q, i, x, y, angle, speed)
    for k = 0, quiet(q, i) and -1 or 2 do
        local wait = k * stroke / speed
        Voices.add(e, x, y, angle, speed, "orb", k > 0 and { clock = e.origin + wait, wait = wait } or nil)
    end
end
function waves.turntable(e, q, lead)
    -- Arms of a spiral. Fly around the record together with them. Later a second
    -- spiral turns against the first, and at the peak they gain an arm.
    local arms = max(3, floor(2 * pi * 250 / (1.3 * q.gap) + 0.5)) + (q.level > 2 and 1 or 0)
    local against = q.level > 1 and odd(q)
    Voices.fan(
        e,
        640,
        360,
        Machines.disc,
        (against and -1 or 1) * lead / 250 + q.scene.index,
        2 * pi,
        arms,
        q.speed,
        "orb"
    )
end
function waves.drumkit(e, q, lead)
    -- Rings of the kick, then of both side drums in turns, then of all three.
    local side = odd(q, q.level > 2 and 2 or 1) == (q.scene.visit % 2 == 1) and "snare" or "hat"
    e.drum = (q.level == 1 or q.level > 2 and not odd(q)) and "kick" or side
    local d = Machines.drums[e.drum]
    local n = max(4, floor(pi * 330 / (q.gap + 2 * stroke) + 0.5))
    -- A high tune leads to the right, below the drums that is against the angle.
    local from = -0.12 + -lead / 330 % (pi / n)
    for i = 0, n - 1 do
        for k = -1, quiet(q, i) and -2 or 1 do
            local u = from + pi * (i + 0.5) / n + k * stroke / 330
            Voices.add(e, d[1] + d[3] * cos(u), d[2] + d[3] * sin(u), u, q.speed, "orb")
        end
    end
end
function waves.equalizer(e, q, lead)
    -- A curtain that sways as it falls. Later it opens in the middle and its halves
    -- sway against each other, and at the peak it has three parts.
    local edges = q.level == 1 and { 64, 1216 }
        or q.level == 2 and { 64, 640, 1216 }
        or { 64, 448, 832, 1216 }
    for k = 1, #edges - 1 do
        local from, to = edges[k], edges[k + 1]
        local wide, i = q.gap + 2 * stroke, 0
        local x = from + ((k % 2 == 1) == (q.level == 1) and 1 or -1) * lead % wide - wide
        while x < to + wide do
            i = i + 1
            for j = -1, quiet(q, i) and -2 or 1 do
                local at = x + j * stroke
                if
                    at > max(70, from + (k > 1 and q.gap / 2 or 0))
                    and at < min(1210, to - (k < #edges - 1 and q.gap / 2 or 0))
                then
                    Voices.add(e, at, 78, pi / 2, q.speed, "orb")
                end
            end
            x = x + wide
        end
    end
end
function waves.rush(e, q)
    -- A column of notes from the right.
    local n = floor(576 / q.gap + 0.5)
    local wide = 576 / n
    for i = 0, n - 1 do
        -- The first column flies through the middle of the last gate, so nobody waits
        -- there, and the next one fills the lanes it left open. At the end each shot
        -- pulls a short train behind it.
        local y = 72 + (q.row - 72 + i * wide) % 576
        -- A thin column keeps the shot in the middle of the gate.
        for k = 0, q.thin and i % 2 == 1 and -1 or q.train or 0 do
            Voices.add(e, 1250 + 34 * k, y, pi, q.speed, "orb")
        end
    end
end
function waves.strings(e, q, lead)
    -- Every string sends its notes the other way, and a high tune lifts them all.
    -- Later they change sides, at the peak again and again.
    local n = max(3, floor(576 / (1.02 * q.gap) + 0.5))
    local wide = 576 / n
    local swap = q.scene.visit + (q.level == 2 and 1 or q.level > 2 and odd(q, 2) and 1 or 0)
    local rows = n + n % 2
    for i = 0, rows - 1 do
        local y = 72 + ((i + 0.5) * wide - lead) % (rows * wide)
        local right = (i + swap) % 2 == 0
        if y > 84 and y < 636 then
            train(e, q, i, right and 70 or 1210, y, right and 0 or pi, 1.35 * q.speed)
        end
    end
end
function waves.lasers(e, q, lead)
    -- A thin rain from the lamps between the beams. They all lean the same way, later
    -- both sides of the stage lean against each other.
    local n, wide = q.gap < 85 and 3 or q.gap < 135 and 2 or 1, 0.84
    local split = q.level == 2 or q.level > 2 and odd(q, 2)
    for i, x in ipairs(Machines.lamps) do
        local side = split and (i < 3 and -1 or i > 3 and 1 or 0) or 1
        for k = 0, n - 1 do
            local u = (0.5 + k + (split and 0 or 0.12 * i)) * wide / n - side * lead / 300
            u = pi / 2 - wide / 2 + (split and i == 3 and wide / 2 or u % wide)
            if k == 0 or not (split and i == 3) then
                train(e, q, i + k, x + 14 * cos(u), 72 + 14 * sin(u), u, q.speed)
            end
        end
    end
end

--- The figure of the song: a flower, a spiral, a wheel, a wave or a weave, drawn
-- by its melody. It opens slowly from the middle and always leaves ways out that
-- are as wide as the mode promises.
local function sign(e, q, s, origin)
    local family = q.family or s.family
    local open, list, cut = (q.gap + 2 * S.core) / 250, Signature.layer(s, family, q.star, q.step), {}
    local half, turn = 0.5 * (q.step % 2), 2 * pi / s.arms
    if family == "weave" then
        -- Pairs of strands cross and part again, as wide as the ways allow.
        local wide = max(0.1, (turn - open) / 2)
        for i = 0, s.arms - 1 do
            for j = 0, 5 do
                for side = -1, 1, j % 3 == 0 and 3 or 2 do
                    cut[#cut + 1] = { (i + half) * turn + (j % 3 == 0 and 0 or side * wide), 30 * j, 1 }
                end
            end
        end
    elseif family == "flower" or family == "wave" then
        -- A double line, open where the drawing is lowest.
        local low, arms = 1, family == "wave" and s.arms - 1 or s.arms
        for k = 2, 16 do
            low = s.contour[k] < s.contour[low] and k or low
        end
        local at, ways = (low - 1) / 16 + (family == "wave" and -half or half), max(3, min(arms, 4))
        for _, b in ipairs(list) do
            local free = true
            for k = 0, ways - 1 do
                local u = 2 * pi * (floor(k * arms / ways) + at) / arms
                free = free and abs((b[1] - u + pi) % (2 * pi) - pi) > open / 2
            end
            if free then
                cut[#cut + 1] = b
                cut[#cut + 1] = { b[1], b[2] + 30, b[3] }
            end
        end
    else
        cut = list
    end
    for _, b in ipairs(cut) do
        local pace = q.speed * b[3]
        local wait = b[2] / pace
        Voices.add(
            e,
            640 + 60 * cos(b[1]),
            360 + 60 * sin(b[1]),
            b[1],
            pace,
            "orb",
            wait > 0 and { clock = origin + wait, wait = wait } or nil
        )
    end
end

--- One line of the song. Every syllable is a short stroke that points as high as it is
-- sung, and a held note is a long line that bends with the voice.
local function sing(c, e, q, v)
    local rule, high = balance.sung, nil
    for i, n in ipairs(q.notes) do
        -- The melody glides, so the strokes of a line stand like beads on a string.
        high = high and 0.35 * high + 0.65 * n.pitch or n.pitch
        local x, y, middle, turn = Themes.mouth(q.voice, q.step, Phrase.tune(c, q.scene, n.time, v))
        local first, last = v(c, "flowClock", n.time) - e.origin, v(c, "flowClock", n.stop) - e.origin
        local long = n.stop - n.time >= Voice.held
        local count = max(0, floor((last - first) * q.speed / stroke))
        for k = 0, long and count or min(2, count) do
            local pitch = long and v(c, "pitch", n.time + (n.stop - n.time) * k / max(1, count)) or high
            local angle = middle
                + turn * rule.wide * (1 - 2 * pitch)
                + (long and 0 or (i % 2 * 2 - 1) * rule.lean)
            local wait = first + k * stroke / q.speed
            Voices.add(
                e,
                x,
                y,
                angle,
                q.speed,
                "orb",
                wait > 0 and { clock = e.origin + wait, wait = wait } or nil
            )
        end
    end
end

-- How high the tune is where the machine of a wave stands.
local function height(c, q, v)
    return q.sway and 0.5 + Phrase.reach * q.sway or v(c, "tune", q.time)
end

function S.shoot(a, q, v)
    local c, e = a.chart, Machines.event(q, "shots")
    e.show, e.voice, e.core, e.shots = true, q.shot, S.core, {}
    e.origin = v(c, "flowClock", q.time)
    e.turned = q.turned
    if q.scene.theme then
        q.voice = q.theme or theme(c.plan, q.scene, q.shot == "sung")
        q.x, q.y = Themes.at(q.voice, height(c, q, v))
    end
    if q.shot == "sign" then
        sign(e, q, c.plan.signature, e.origin)
    elseif q.shot == "sung" then
        sing(c, e, q, v)
    elseif q.theme then
        Themes.wave(e, q, c.plan.signature, q.slide or v(c, "lead", q.time), height(c, q, v), Voices.add)
    else
        waves[q.machine](e, q, q.slide or v(c, "lead", q.time))
    end
    return Machines.finish(c, e, v)
end
-- The body of a shot as it is drawn.
S.core = 8

--- Two beams swing slowly through the room and split it in three.
function S.beam(q, mode)
    local e = Machines.event(q, "step")
    local side = q.step % 2 == 0 and 1 or -1
    e.steps, e.rise, e.hold, e.thick, e.beams = true, 0.12, q.hold, 0.4 * mode.light, {}
    local lean = 0.36
    for _, x in ipairs({ Machines.lamps[2], Machines.lamps[4] }) do
        e.beams[#e.beams + 1] = { x, 72, pi / 2 + side * lean, -2 * side * lean / q.hold }
    end
    e.stop = q.time + q.hold
    return e
end

-- ---------------------------------------------------------------- Strikes

--- Patterns walk one place per strike and turn around after eight, so the eye
-- learns them and the next one is no surprise.
local function walk(q)
    local n = (q.step - 1) % 16
    return (n < 8 and n or 15 - n) + q.scene.index
end

-- Every strike leaves at least half of the room and two ways out.
local shapes = {}
function shapes.equalizer(e, q, hard)
    local wide = hard and 1 or 2
    e.rects, e.hang = {}, q.drum == "snare"
    for i = 0, 7 do
        if (i - walk(q)) % (2 * wide) < wide then
            local x = 64 + 144 * i
            -- Neighbours form one block, so there is no hair line between them.
            local last = e.rects[#e.rects]
            if last and last[3] == x then
                last[3] = x + 144
            else
                e.rects[#e.rects + 1] = { x, 72, x + 144, 648 }
            end
        end
    end
end
function shapes.turntable(e, q)
    -- Three burning fans turn by one slice on every strike.
    local size = 2 * pi / Machines.slices
    e.wedges = {}
    for i = 0, Machines.slices - 1 do
        if (i - walk(q)) % 4 < 2 then
            e.wedges[#e.wedges + 1] = { (i + 0.5) * size, 760 }
        end
    end
end
function shapes.strings(e, q, hard)
    e.kind, e.lines, e.thick = "string", {}, 40
    for i, y in ipairs(Machines.strings) do
        if (i - walk(q)) % (hard and 2 or 3) == 0 then
            e.lines[#e.lines + 1] = { 640, y, 0, 1 }
        end
    end
end
function shapes.drumkit(e, q, _, mode)
    if q.step % 3 == 0 then
        -- The snare cuts the room with parallel sticks and leans the other way next time.
        local u = (q.step % 2 == 0 and 1 or -1) * 0.62
        local nx, ny = cos(u), sin(u)
        e.kind, e.lines, e.thick = "snare", {}, 30
        for k = -4, 4 do
            local s = 640 * nx + 360 * ny + mode.sticks * (k + (q.step / 3 % 3) / 3)
            e.lines[#e.lines + 1] = { s * nx, s * ny, nx, ny }
        end
        return
    end
    -- The kick is a wave that walks away from its drum, one ring per strike.
    local d, k = Machines.drums.kick, (q.step - 1 - floor((q.step - 1) / 3)) % 6
    e.kind, e.arcs = "kick", {}
    for i = 0, mode.rings - 1 do
        local near = d[3] + 118 * ((k + 3 * i) % 6)
        e.arcs[#e.arcs + 1] = { d[1], d[2], near, near + 118, -0.3, pi + 0.3 }
    end
end

function shapes.own(e, q, hard, mode)
    shapes[q.scene.theme == "chorus" and q.themes.chorus.strike or q.themes.main.strike](e, q, hard, mode)
end

--- One strike. It is skipped when shots and strike together would trap somebody.
function S.make(a, q, v)
    local mode = balance.show[a.chart.mode or "normal"]
    if q.beam then
        return S.beam(q, mode)
    elseif q.shot then
        return S.shoot(a, q, v)
    end
    local e = Machines.event(q, "step")
    e.steps, e.round, e.scored = true, true, true
    q.themes = a.chart.plan.themes
    e.impactTime, e.rise, e.hold = q.impactTime, Steps.rise, mode.hold
    shapes[q.machine](e, q, a.chart.mode == "hell", mode)
    e.stop = q.impactTime + e.hold
    if Steps.escape(a, e, v) or not Steps.escape(a, nil, v) then
        return e
    end
    a.stats.skipped = a.stats.skipped + 1
end

return S
