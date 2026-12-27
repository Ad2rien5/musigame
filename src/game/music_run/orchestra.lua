local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Shots = require("music_run.shots")
local Signature = require("music_run.signature")
local Groove = require("music_run.groove")
local balance = require("music_run.balance")
local Voices = require("music_run.voices")
local Show = require("music_run.show")
-- Turns a song into scenes. One machine owns the stage at a time. It calls a
-- rhythm with harmless light, then answers with the same rhythm for real.
local O = {}
local sin = math.sin
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

local function bars(c, plan)
    local down, d, list = c.downbeats or {}, 1, {}
    for _, t in ipairs(plan.beats) do
        if t >= plan.start and t < plan.finish then
            while down[d] and down[d] < t - 0.055 do
                d = d + 1
            end
            local bar = list[#list]
            local marked = down[d] and math.abs(down[d] - t) < 0.055
            local split = not bar
                or marked and #bar.beats >= 3
                or #bar.beats >= (#down > 0 and 6 or 4)
                or t - bar.beats[#bar.beats] > 2
            if split then
                if bar then
                    bar.stop = t
                end
                bar = { time = t, beats = {} }
                list[#list + 1] = bar
            end
            bar.beats[#bar.beats + 1] = t
        end
    end
    if #list > 0 then
        list[#list].stop = plan.finish
    end
    return list
end

local function stage(plan, list, least, most)
    local scenes, first = {}, 1
    local function part(t)
        for i = #plan.parts, 1, -1 do
            if t >= plan.parts[i].time - 0.3 then
                return plan.parts[i], i
            end
        end
        return plan.parts[1], 1
    end
    for i = 2, #list + 1 do
        local start = list[first].time
        local now = list[i] and list[i].time or plan.finish
        local _, before = part(list[i - 1].time)
        local _, after = part(now)
        local left = plan.finish - now
        local cut = now - start >= least and after ~= before or now - start >= most
        if not list[i] or cut and left >= math.min(10, least - 1) then
            local scene = { index = #scenes + 1, time = start, stop = now, bars = {} }
            for j = first, i - 1 do
                scene.bars[#scene.bars + 1] = list[j]
            end
            scene.phase = part((start + now) / 2)
            -- The last bar belongs to the player.
            local rest = scene.bars[#scene.bars]
            scene.rest = rest.time
            scene.clear = math.min(now, rest.time + 0.4 * (rest.stop - rest.time))
            scenes[#scenes + 1] = scene
            first = i
        end
    end
    return scenes
end

--- Pick the loudest drum moments of one bar, spaced for a human to answer.
local function rhythm(c, bar, star, count, v, least)
    local options = {}
    local function consider(i, t, weight)
        local power = 0
        for k = -1, 1 do
            local at = t + k * 0.04
            power = math.max(power, v(c, "kick", at), v(c, "snare", at), 0.6 * v(c, "hat", at), 0.4 * v(c, "other", at))
        end
        if v(c, "energy", t) > 0.025 then
            options[#options + 1] = { index = i, time = t, power = power * weight }
        end
    end
    for i, t in ipairs(bar.beats) do
        consider(i, t, i == 1 and 1.3 or 1)
        local after = bar.beats[i + 1] or bar.stop
        if after - t > 0.72 or star >= 4 and v(c, "kick", (t + after) / 2) > 0.5 then
            consider(i + 0.5, (t + after) / 2, 0.8)
        end
    end
    table.sort(options, function(a, b)
        return a.power > b.power or a.power == b.power and a.time < b.time
    end)
    local picked, space = {}, math.max(least, ({ 0.55, 0.48, 0.42, 0.34, 0.3 })[star])
    for _, o in ipairs(options) do
        local free = #picked < count
        for _, x in ipairs(picked) do
            free = free and math.abs(x.time - o.time) >= space
        end
        if free then
            picked[#picked + 1] = o
        end
    end
    table.sort(picked, function(a, b)
        return a.time < b.time
    end)
    return picked
end

-- Which part of the cast plays a new phrase. 1 is the song's own machine.
local parts = { { 1, 2 }, { 1, 2 }, { 1, 2, 1, 3 }, { 1, 2, 3 }, { 1, 2, 3 } }
-- Enemies join one by one after the opening and return for the climax.
local guests = {
    { "tweeter" },
    { "tweeter", "homing" },
    { "tweeter", "homing" },
    { "tweeter", "homing", "swarm" },
    { "homing", "tweeter", "swarm" },
}
-- Seconds between two blows of the speaker and two flashes in the dark.
local shelter, glow = { 2.3, 2.1, 1.9, 1.75, 1.65 }, { 2, 1.7, 1.4, 1.2, 1.05 }
-- Seconds between two gates and how long each one is in flight.
local gates, flight = { 1.25, 1.05, 0.86, 0.82, 0.76 }, { 1.8, 1.6, 1.4, 1.35, 1.3 }
local bends = { {}, {}, { "split" }, { "split", "turn" }, { "turn", "split" } }

--- Short gaps in the music, compared with the seconds around them.
local function hush(c)
    local e, sum, mask, voice = c.features.energy, { 0 }, {}, {}
    for i = 1, #e do
        sum[i + 1], mask[i] = sum[i] + e[i], 0
    end
    local reach, from, last = 3 * c.fps, nil, -9 * c.fps
    for i = 1, #e + 1 do
        local a, b = math.max(1, i - reach), math.min(#e, i + reach)
        if e[i] and e[i] < 0.25 * (sum[b + 1] - sum[a]) / (b - a + 1) then
            from = from or i
        elseif from then
            local long = (i - from) / c.fps
            if long >= 0.24 and long < 2.5 and from - last > 4 * c.fps then
                last = i
                for k = from, i - 1 do
                    mask[k] = 1
                end
            end
            from = nil
        end
    end
    -- The voice leads. Instrumental songs hand the lead to the other layer.
    local function loud(list)
        local sorted = {}
        for i, x in ipairs(list or {}) do
            sorted[i] = x
        end
        table.sort(sorted)
        return sorted[math.max(1, math.floor(0.9 * #sorted))] or 0
    end
    local lead = loud(c.features.vocals) > 0.25 and c.features.vocals or c.features.other or {}
    local level, now, quiet = 0.35 * loud(lead), 0, 99
    for i = 1, #e do
        quiet = (lead[i] or 0) > level and level > 0.02 and 0 or quiet + 1 / c.fps
        now = clamp(now + (quiet < 0.5 and 2.5 or -2.5) / c.fps, 0, 1)
        voice[i] = now
    end
    c.features.hush, c.features.voice = mask, voice
    -- Quiet recordings play their instruments too: a layer sounds when it is
    -- loud for itself.
    c.loud = { vocals = math.max(0.05, loud(c.features.vocals)), other = math.max(0.05, loud(c.features.other)), bass = math.max(0.05, loud(c.features.bass)) }
end

--- Walls breathe with the bass, close in before the song opens up, then let go.
local function walls(c, scenes)
    local list, now, bass, j = {}, 0, 0, 1
    for k = 1, #c.features.energy do
        local t = (k - 1) / c.fps
        while scenes[j + 1] and scenes[j].stop <= t do
            j = j + 1
        end
        local s, after = scenes[j], scenes[j + 1]
        bass = bass + ((c.features.bass[k] or 0) - bass) * 0.25
        local want = 0
        if t >= s.time and t < s.stop then
            local rise = after and after.heat - s.heat > 0.12
            local u = (t - s.time) / (s.stop - s.time)
            -- In flight there are no walls at all.
            want = s.special and 0 or 22 * clamp(bass, 0, 1) + (rise and 40 * u or s.index > 1 and 10 or 0)
        end
        now = now + clamp(want - now, -500 / c.fps, 70 / c.fps)
        list[k] = clamp(now, 0, 60)
    end
    c.features.walls = list
end

--- One step per beat. Every wave flies exactly one step from beat to beat and
-- most of it at once, so all waves of a pattern stand on the same lines each time
-- the drum sounds and pass the player on the beat, not only leave on it.
function O.lunge(plan, count, fps, still)
    local steps, clock, j, last = plan.steps, { 0 }, 1, nil
    local function at(t)
        while steps and steps[j + 1] and steps[j + 1] - 0.03 <= t do
            j = j + 1
        end
        local from, to = steps and steps[j], steps and steps[j + 1]
        if not from or not to or t < from - 0.03 or to - from > 1.6 * plan.unit then
            return nil
        end
        local dt = t - from + 0.03
        local u = math.min(1, dt / 0.13)
        return j + 0.82 * u * u * (3 - 2 * u) + 0.18 * dt / (to - from)
    end
    for k = 1, count do
        local now = at((k - 1) / fps)
        local gain = now and last and (now - last) * plan.unit or 1 / fps
        last = now
        clock[k] = (clock[k - 1] or 0) + (still[k] > 0 and 0 or clamp(gain, 0, plan.unit))
    end
    return clock
end

--- The way the melody goes. A rising tune pushes every pattern to one side and a
-- falling one back to the other, so the ear knows where the ways through go. `lead`
-- is the distance in pixels, `turn` the direction from -1 to 1. While nobody
-- sings, the pattern keeps its direction.
function O.follow(c, plan)
    local pitch, voice, count = c.features.pitch or {}, c.features.voice, #c.features.flowClock
    local smooth, wide = {}, math.max(1, math.floor(0.16 * c.fps))
    local sorted = {}
    for i = 1, count do
        local sum, n = 0, 0
        for k = math.max(1, i - wide), math.min(count, i + wide) do
            if voice[k] > 0.5 and pitch[k] then
                sum, n = sum + pitch[k], n + 1
            end
        end
        smooth[i] = n > 0 and sum / n or nil
        sorted[#sorted + 1] = smooth[i]
    end
    table.sort(sorted)
    local function at(u)
        return sorted[math.max(1, math.ceil(u * #sorted))] or 0
    end
    -- Only a clear step up or down turns the pattern, not every shake of a voice.
    local step = math.max(0.015, 0.22 * (at(0.9) - at(0.1)))
    local way, side, from, best, peak = {}, 1, 1, nil, 1
    for i = 1, count do
        local p = smooth[i]
        if p and (not best or side * (p - best) >= 0) then
            best, peak = p, i
        elseif p and side * (best - p) > step then
            -- The tune turned at its last peak, and so does the pattern.
            for k = from, peak do
                way[k] = side
            end
            from, side, best, peak = peak + 1, -side, p, i
        end
    end
    for k = from, count do
        way[k] = side
    end
    local lead, turn, far, now = {}, {}, 0, way[1] or 1
    local pace = balance.story.slide / plan.beat / c.fps
    for i = 1, count do
        now = clamp(now + clamp(way[i] - now, -10 / c.fps, 10 / c.fps), -1, 1)
        far = far + (c.features.hush[i] > 0 and 0 or now * pace)
        lead[i], turn[i] = far, now
    end
    c.features.lead, c.features.turn = lead, turn
end

--- One curve drives the whole level: how hot the song is right now, compared
-- with the rest of this level. The opening and the ending are held back.
local function warm(c, plan)
    local lo, hi, heat, flow = 1, 0, {}, c.features.flow
    for _, p in ipairs(plan.parts) do
        lo, hi = math.min(lo, p.norm), math.max(hi, p.norm)
    end
    local now, i, length = 0, 1, plan.finish - plan.start
    local opening = math.min(0.5 * length, math.max(28, 0.3 * length))
    for k = 1, #c.features.energy do
        local t = (k - 1) / c.fps
        while plan.parts[i + 1] and plan.parts[i + 1].time <= t do
            i = i + 1
        end
        local u = clamp((t - plan.start) / length, 0, 1)
        local want = 0.75 * (plan.parts[i].norm - lo) / math.max(0.2, hi - lo) + 0.25 * plan.parts[i].norm
        want = math.min(want, 0.12 + 0.88 * u * length / opening, u > 0.9 and 0.4 or 1)
        -- A drop arrives at once. Cooling down takes a moment.
        now = k == 1 and want or now + clamp(want - now, -0.4 / c.fps, 1.4 / c.fps)
        heat[k] = clamp(now, 0, 1)
    end
    c.features.heat = heat
    if not flow then
        return
    end
    hush(c)
    local still = c.features.hush
    local clock, steps = { 0 }, {}
    for k = 2, #flow do
        local speed = 0.46 + 0.46 * heat[k] + 0.5 * (flow[k] - 0.66)
        clock[k] = clock[k - 1] + (still[k] > 0 and 0 or clamp(speed, 0.36, 1) / c.fps)
    end
    c.features.flowClock, plan.steps = clock, nil
    -- The grid every pattern of the game stands on. Slow songs step on half beats.
    local gaps = {}
    for j = 2, #plan.beats do
        gaps[#gaps + 1] = plan.beats[j] - plan.beats[j - 1]
    end
    table.sort(gaps)
    plan.beat = gaps[math.ceil(#gaps / 2)] or 0.5
    local halves = plan.beat > 0.62 and 2 or 1
    plan.unit = plan.beat / halves
    if not c.classic then
        plan.steps = plan.grid and {} or nil
        for j, t in ipairs(plan.steps and plan.beats or {}) do
            for k = 0, plan.beats[j + 1] and halves - 1 or 0 do
                plan.steps[#plan.steps + 1] = t + (plan.beats[math.min(#plan.beats, j + 1)] - t) * k / halves
            end
        end
        c.features.flowClock = O.lunge(plan, #flow, c.fps, still)
        O.follow(c, plan)
        return
    end
    if not plan.grid then
        return
    end
    -- With a trusted grid the world lunges on every beat and hangs in between.
    -- Slow songs also step on the half beat. The distance per beat is unchanged.
    for j, t in ipairs(plan.beats) do
        steps[#steps + 1] = t
        local after = plan.beats[j + 1]
        if after and after - t > 0.62 then
            steps[#steps + 1] = (t + after) / 2
        end
    end
    local stepped, j = {}, 1
    local function at(t)
        local n = clamp(t * c.fps, 0, #clock - 1)
        local k = math.floor(n)
        return clock[k + 1] + ((clock[k + 2] or clock[k + 1]) - clock[k + 1]) * (n - k)
    end
    local function kick(t)
        return (c.features.kick or {})[1 + math.floor(t * c.fps + 0.5)] or 0
    end
    for k = 1, #clock do
        local t = (k - 1) / c.fps
        while steps[j + 1] and steps[j + 1] <= t do
            j = j + 1
        end
        local from, to = steps[j], steps[j + 1]
        local before, reached = stepped[k - 1] or 0, nil
        if still[k] > 0 then
            reached = before
        elseif from and to and t >= from and to - from < 1.2 then
            local hard = 0.5 + 0.2 * clamp(kick(from), 0, 1)
            local u = (t - from) / (to - from)
            local jump = 1 - (1 - math.min(1, u / 0.5)) ^ 2
            reached = at(from) + (at(to) - at(from)) * ((1 - hard) * u + hard * jump)
        else
            reached = at(t)
        end
        -- After a freeze the world catches up quickly, never in one jump.
        stepped[k] = clamp(reached, before, before + 3 / c.fps)
    end
    c.features.flowClock, plan.steps = stepped, steps
end

--- Special scenes break the routine: a flight through gates, cover from a giant
-- speaker and a spotlight in the dark. A song gets at most two kinds, the ones
-- its sound asks for. The climax always keeps the song's own machine.
function O.kinds(plan, scenes)
    local z = plan.profile
    local sum = z.drums + z.bass + z.vocals + z.other + z.hat + 1e-6
    local rise = 0
    for i = 2, #scenes do
        rise = math.max(rise, scenes[i].heat - scenes[i - 1].heat)
    end
    local list = {
        { "rush", (rise - 0.32) / 0.1 + 0.4 },
        { "cover", ((z.drums + 0.6 * z.bass) / sum - 0.316) / 0.045 },
        { "spot", (z.vocals / sum - 0.233) / 0.088 },
    }
    table.sort(list, function(a, b)
        return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
    end)
    return #scenes >= 6 and { list[1][1], list[2][1] } or { list[1][1] }
end
--- How well a scene suits a special, or nil when it does not fit at all.
local function suits(kind, scenes, i, climax)
    local s = scenes[i]
    if i == 1 or i == #scenes or s == climax or #s.bars < 4 then
        return nil
    elseif kind == "spot" then
        return s.heat < 0.72 and 1 - s.heat or nil
    end
    return s.heat > 0.3 and s.heat + math.max(0, s.heat - scenes[i - 1].heat) or nil
end
local function specials(plan, scenes, climax)
    local function place(kind, away)
        local best, score
        for i, s in ipairs(scenes) do
            local x = not s.special and suits(kind, scenes, i, climax)
            for _, other in ipairs(scenes) do
                -- Two specials never follow each other.
                if x and other.special and math.abs(other.index - i) < (other.special == kind and away or 2) then
                    x = nil
                end
            end
            if x and (not best or x > score) then
                best, score = s, x
            end
        end
        if best then
            best.special = kind
        end
    end
    for _, kind in ipairs(plan.kinds) do
        place(kind, 4)
    end
    if #scenes >= 9 and plan.kinds[1] == "rush" then
        place("rush", 4)
    end
end

--- Before the song opens up everything hangs in the air for one beat and does no
-- harm. On the first beat of the hot scene it all takes off together.
local function hang(c, plan, scenes)
    plan.hangs = {}
    local still, clock, burst = c.features.hush, c.features.flowClock, {}
    for i = 2, #scenes do
        local s, before = scenes[i], scenes[i - 1]
        if s.style and before.style and s.style.name == "chorus" and before.style.name ~= "chorus" then
            local beats = before.bars[#before.bars].beats
            local from = math.max(beats[#beats], s.time - 0.8)
            if s.time - from > 0.2 then
                plan.hangs[#plan.hangs + 1] = { from = from, to = s.time }
                for k = 1 + math.ceil(from * c.fps), math.floor(s.time * c.fps) do
                    still[k] = 1
                end
                for k = 1 + math.floor(s.time * c.fps), math.floor((s.time + 0.6) * c.fps) do
                    burst[k] = c.classic and 1.6 or 1
                end
            end
        end
    end
    -- The world stops for good here. It never has to catch up.
    local last, now = clock[1], clock[1]
    for k = 2, #clock do
        local gain = clock[k] - last
        last = clock[k]
        now = now + (still[k] > 0 and 0 or gain * (burst[k] or 1))
        clock[k] = now
    end
end

--- The way out is composed first, then attacks are placed around it.
-- A design may choose the machine, the guest, the turning direction and the
-- flights of each scene. Without one the song's own defaults apply.
function O.compose(c, plan, v, design)
    local list = bars(c, plan)
    if #list == 0 then
        plan.scenes = {}
        return {}
    end
    warm(c, plan)
    local star = plan.profile.difficulty
    local scenes, events, seen = stage(plan, list, c.classic and 12 or 8, c.classic and 19 or 12), {}, {}
    local cast, new, previous = Machines.cast(plan.profile), 0, nil
    plan.cast = cast
    local climax
    for _, scene in ipairs(scenes) do
        local sum, n = 0, 0
        for _, bar in ipairs(scene.bars) do
            bar.heat = v(c, "heat", (bar.time + bar.stop) / 2)
            sum, n = sum + bar.heat, n + 1
        end
        scene.heat = sum / n
        climax = (not climax or scene.heat > climax.heat) and scene or climax
    end
    local peak, slots = climax.bars, {}
    plan.kinds = O.kinds(plan, scenes)
    for i, scene in ipairs(scenes) do
        local s = { index = i, time = scene.time, stop = scene.stop, heat = scene.heat, id = scene.phase.id, bars = #scene.bars }
        s.fixed = i == 1 or scene == climax
        s.gene = design and design.scenes[i] or nil
        s.allows = {}
        for _, kind in ipairs(plan.kinds) do
            s.allows[kind] = suits(kind, scenes, i, climax) and true or nil
        end
        scene.slot, slots[i] = s, s
        scene.special = s.gene and s.gene.special and s.allows[s.gene.special] and s.gene.special or nil
        scene.mirror = s.gene and s.gene.mirror or nil
    end
    plan.slots = slots
    plan.climax = climax
    plan.signature = Signature.read(c, plan.profile, list, peak, v)
    -- `classic` levels keep the older crowd of shots. The game plays patterns.
    local classic = c.classic
    if classic and not design then
        specials(plan, scenes, climax)
    end
    if classic then
        walls(c, scenes)
    end
    local joined, bent, signed = 0, 0, 0
    for number, scene in ipairs(scenes) do
        local p = scene.phase
        -- A returning phrase brings its machine and its path back.
        local role = seen[p.id]
        if scene.special then
            role = { machine = scene.special, visits = 0 }
        end
        if scene == climax and number > 1 then
            role = { machine = cast[1], visits = 0 }
        elseif not role or role == previous then
            new = new + 1
            role = { machine = cast[parts[star][1 + (new - 1) % #parts[star]]], visits = 0 }
            seen[p.id] = role
        end
        local gene = scene.slot.gene
        if gene and not scene.slot.fixed and not scene.special then
            role = { machine = gene.machine, visits = 0 }
        end
        role.visits = role.visits + 1
        scene.machine, scene.visit, previous = role.machine, role.visits, role
        if not scene.special and number > 1 and number < #scenes and scene.heat > 0.3 then
            joined = joined + 1
            scene.guest = scene == climax and guests[star][#guests[star]] or guests[star][1 + (joined - 1) % #guests[star]]
            scene.minions = scene.guest == "tweeter" and star > 3 and 2 or (scene.guest == "tweeter" or scene.guest == "homing") and 1 or 0
        end
        if gene and not scene.slot.fixed and scene.guest then
            scene.guest = gene.guest ~= "none" and gene.guest or nil
            scene.minions = scene.guest == "tweeter" and star > 3 and 2 or (scene.guest == "tweeter" or scene.guest == "homing") and 1 or 0
        end
        if not classic then
            scene.guest, scene.minions, scene.special = nil, 0, nil
        end
        scene.slot.machine, scene.slot.guest, scene.slot.special = scene.machine, scene.guest, scene.special
        if #bends[star] > 0 and scene.machine ~= "equalizer" and not scene.special and (scene == climax or star > 3 and scene.heat > 0.75) then
            bent = bent + 1
            scene.twist = bends[star][1 + (bent - 1) % #bends[star]]
        end
    end
    plan.scenes = scenes
    for _, scene in ipairs(scenes) do
        if not scene.special then
            local sung = 0
            for _, bar in ipairs(scene.bars) do
                sung = sung + v(c, "voice", (bar.time + bar.stop) / 2) / #scene.bars
            end
            local after = scenes[scene.index + 1]
            scene.groove, scene.star = Groove.read(c, scene.bars, v), star
            scene.style = Voices.style(scenes, scene.index, climax, sung)
            -- Shots outlive their scene. Only a special scene wants an empty room.
            local clean = not after or after.special
            scene.open = clean and scene.clear - 0.3 or scene.stop - 0.05
            scene.leave = clean and scene.clear or after.stop
            if not classic then
                scene.clear, scene.open, scene.leave = scene.stop - 0.2, scene.stop - 0.2, scene.stop
            end
        end
    end
    hang(c, plan, scenes)
    if not classic then
        local last
        for i = 2, #scenes do
            -- A chorus, or any place where the song clearly opens up.
            local s, before = scenes[i], scenes[i - 1]
            local opens = s.style.name == "chorus" and before.style.name ~= "chorus" or s.heat - before.heat > 0.15
            local far = s.time - (last or plan.start - 10)
            if far > 18 and (opens or far > 30 and s.style.name == "chorus") then
                s.blast, last = true, s.time
            end
        end
        if not last and climax.index > 1 then
            climax.blast = true
        end
        Show.cast(c, plan, v)
        for i, scene in ipairs(scenes) do
            -- Shots outlive their scene, so patterns flow into each other. Only
            -- a quiet scene wants an empty room.
            local after = scenes[i + 1]
            scene.leave = after and not after.special and after.stop or after and after.blast and scene.stop + 0.1 or scene.stop
        end
    end
    plan.route = Route.compose(c, scenes, star, v, not classic and balance.show[c.mode or "normal"].drift)
    if not classic then
        events = Show.compose(c, plan, v)
    end
    for number, scene in ipairs(classic and scenes or {}) do
        local p = scene.phase
        local step, last = 0, scene.time - 9
        local function support(at, cue)
            cue.machine, cue.scene, cue.phase, cue.star = scene.machine, scene, p, star
            cue.time, cue.launchTime, cue.impactTime, cue.warningTime = at, at, at, at - 0.9
            cue.support, cue.pattern = true, scene.guest
            events[#events + 1] = cue
        end
        for b = 1, scene.special == "rush" and #scene.bars - 1 or 0 do
            -- Gates arrive with the drums and leave a few steps earlier.
            local bar = scene.bars[b]
            -- They follow each other faster as the flight goes on.
            local space = gates[star] * (1.25 - 0.3 * b / #scene.bars) + 0.3 * (1 - bar.heat)
            for _, o in ipairs(rhythm(c, bar, star, 4, v, space)) do
                local from
                for _, t in ipairs(plan.steps or plan.beats) do
                    from = t >= scene.time - 0.01 and t <= o.time - flight[star] and t or from
                end
                if from and o.time - from < flight[star] + 1 and o.time - last >= 0.9 * space and o.time < scene.clear - 0.2 then
                    step, last = step + 1, o.time
                    events[#events + 1] = {
                        machine = "rush",
                        scene = scene,
                        phase = p,
                        star = star,
                        force = bar.heat,
                        step = step,
                        time = from,
                        launchTime = from,
                        impactTime = o.time,
                        arrive = o.time,
                        warningTime = from - 0.9,
                        pattern = "rush",
                        power = o.power,
                        soft = star < 3 and step % 4 == 2 and o.power < 0.75,
                    }
                end
            end
        end
        -- Inside a medley there is no pause: the next machine is called over the last.
        for b = 2, (scene.special == "cover" or scene.special == "spot") and #scene.bars - 1 or 1 do
            -- One simple blow at a time, on the strongest drums of the bar.
            local bar, call = scene.bars[b], scene.bars[b - 1]
            local space = (scene.special == "cover" and shelter or glow)[star] + 0.4 * (1 - bar.heat)
            for _, o in ipairs(rhythm(c, bar, star, 3, v, space)) do
                if o.time - last >= 0.95 * space and o.time < scene.clear - 0.35 and v(c, "hush", o.time + 0.1) < 0.1 then
                    step = step + 1
                    events[#events + 1] = {
                        machine = scene.special,
                        scene = scene,
                        phase = p,
                        star = star,
                        force = bar.heat,
                        step = step,
                        wait = math.min(4, o.time - last),
                        time = o.time,
                        launchTime = o.time,
                        impactTime = o.time,
                        warningTime = o.time - math.max(1.2, math.min(1.9, bar.time - call.time)),
                        pattern = scene.special,
                        power = o.power,
                    }
                    last = o.time
                end
            end
        end
        local voiced = {}
        if scene.style then
            Voices.settle(c, scene, v)
        end
        for b = scene.special and #scene.bars + 1 or number == 1 and 2 or 1, #scene.bars do
            local bar = scene.bars[b]
            local after, chorus = scenes[number + 1], scene.style.name == "chorus"
            local function emit(cue)
                if cue.chase then
                    support(cue.time, { enemy = "homing", chase = true })
                    return
                end
                step = step + 1
                cue.machine, cue.scene, cue.phase, cue.star, cue.step = scene.machine, scene, p, star, step
                cue.force, cue.seed, cue.mode = scene.heat, p.id or scene.index, c.mode
                cue.launchTime, cue.impactTime = cue.time, cue.time
                cue.warningTime = cue.time - (cue.lead or 0.9)
                cue.pattern, cue.sprite = scene.machine, Signature.sprite[plan.signature.family]
                if cue.voice then
                    voiced[#voiced + 1] = cue
                end
                events[#events + 1] = cue
            end
            local answer = scene.guest and (Voices.rests(scene, b) and b > 1 or scene.style.name == "verse" and b % 4 == 0)
            -- The song signs the first bar of every chorus and returns to it later.
            local sign = chorus and (b - 1) % 8 == 0 and #bar.beats > 1
            if sign then
                local layers = { bar.beats[1], star > 1 and bar.beats[3] or nil }
                signed = signed + 1
                emit({ time = bar.beats[1], layers = layers, power = 1, lead = 1.2, debut = signed == 1, duet = scene == climax and star > 1, twist = scene.twist })
            end
            local fill = scene.groove.fills[b] and b > 2 and not scene.groove.fills[b - 1] and bar.time < scene.open
            if fill and not sign and not answer and scene.heat > 0.4 and v(c, "hush", bar.time + 0.1) < 0.1 then
                emit({ time = bar.time, accent = true, big = true, drum = "snare", power = 1, wait = 1, lead = 1.1 })
            end
            Voices.bar(c, scene, b, v, emit, sign or answer)
            if answer and not (after and after.special and b == #scene.bars) then
                -- The drums rest for one bar and the enemies answer.
                if scene.guest == "swarm" then
                    local burst = (scene.bars[b + 2] or bar).time
                    if burst - bar.time > 1.8 then
                        support(bar.time, { minion = 1, burst = burst })
                        -- One hunter joins the swarm. Lead it into the crowd.
                        if bar.beats[2] then
                            support(bar.beats[2], { enemy = "homing" })
                        end
                    end
                else
                    local two = scene.heat > 0.5 and bar.beats[3]
                    support(bar.beats[1], { minion = 1 })
                    if two and two - bar.beats[1] > 0.6 then
                        support(two, { minion = math.max(1, scene.minions), enemy = scene.guest == "homing" and "tweeter" or nil })
                    end
                end
            end
        end
        if scene.style then
            Voices.fit(c, scene, voiced, v)
        end
    end
    -- The machine can only fall apart on the last beat of the last hot scene, so
    -- an early climax never empties the rest of the song.
    local last = climax
    for i = climax.index + 1, #scenes do
        if scenes[i].heat >= 0.85 * climax.heat and not scenes[i].special then
            last = scenes[i]
        end
    end
    plan.last = last
    plan.finale = last.clear - 0.05
    -- A busier song offers more shots to send back, so its machine lasts longer.
    local count = 0
    for i = 1, last.index do
        count = count + (scenes[i].count or 0)
    end
    plan.toughness = math.max(4, math.ceil(balance.toughness * count))
    if not classic then
        -- The player strikes back whenever the song opens up, and once more at the
        -- end. More than half of that power breaks the machine.
        plan.blasts = {}
        for _, scene in ipairs(scenes) do
            plan.blasts[#plan.blasts + 1] = scene.blast and scene.time or nil
        end
        plan.toughness = balance.duel.toughness * (#plan.blasts + 1)
    end
    for _, t in ipairs(plan.beats) do
        if t > last.time and t <= last.clear then
            plan.finale = t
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

--- What a designer may choose from on this difficulty.
function O.choices(plan)
    local star = plan.profile.difficulty
    local list, known = { "none" }, {}
    for _, name in ipairs(guests[star]) do
        list[#list + 1] = name
    end
    local cast = {}
    for _, k in ipairs(parts[star]) do
        if not known[k] then
            known[k], cast[#cast + 1] = true, plan.cast[k]
        end
    end
    return cast, list
end

function O.scene(plan, t)
    for _, s in ipairs(plan.scenes or {}) do
        if t < s.stop then
            return s
        end
    end
end

function O.live(a, t, v)
    local n = 0
    for _, e in ipairs(a.active) do
        if e.shots and e.time <= t then
            local clock = v(a.chart, e.timer or "flowClock", t)
            for _, b in ipairs(e.shots) do
                if not b.out or clock < b.out and clock >= (b.from or 0) then
                    n = n + 1
                end
            end
        end
    end
    return n
end

local steps =
    { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local slices = 28

-- The lane wanders across the arena and follows the sung pitch, so holding one
-- position is never what the music leaves open.
local function guide(c, t, v)
    local x = 640 + 400 * sin(0.62 * t)
    local y = 400 + 110 * sin(0.97 * t)
    local voice = v(c, "vocals", t)
    return x, y + clamp(voice * 1.5, 0, 1) * (clamp(v(c, "route", t), 170, 590) - y)
end

local function search(a, at, sim, v)
    local c = a.chart
    local list, frames = {}, {}
    for i, e in ipairs(a.active) do
        list[i] = e
    end
    local px, py = a.player.x, a.player.y
    return coroutine.create(function()
        -- Stamp every hazard once on a half-cell grid instead of testing it per cell.
        for k = 1, slices * 2 do
            local t, frame = at + k / 16, {}
            for _, e in ipairs(list) do
                if t >= e.time and t <= e.stop then
                    local h = sim.shape(c, e, t, true)
                    if h.shots then
                        for _, b in ipairs(h.shots) do
                            local x, y = b.x + b.dx * h.distance, b.y + b.dy * h.distance
                            local live = Shots.live(h, b)
                            for j = live and math.max(0, math.ceil((y - 104) / 16)) or 35, math.min(34, math.floor((y - 72) / 16)) do
                                for i = math.max(0, math.ceil((x - 98) / 18)), math.min(62, math.floor((x - 66) / 18)) do
                                    if (82 + 18 * i - x) ^ 2 + (88 + 16 * j - y) ^ 2 < 256 then
                                        frame[j * 64 + i] = true
                                    end
                                end
                            end
                        end
                    else
                        for j = 0, 34 do
                            for i = 0, 62 do
                                if sim.danger(e.kind, h, 82 + 18 * i, 88 + 16 * j, 9) then
                                    frame[j * 64 + i] = true
                                end
                            end
                        end
                    end
                end
            end
            frames[k] = frame
            coroutine.yield()
        end
        -- Spread over every reachable cell, so "no lane" means there is none.
        local col, row = clamp(math.floor((px - 64) / 36), 0, 31), clamp(math.floor((py - 72) / 32), 0, 17)
        -- Someone already standing in a hazard may walk out of it first.
        local inside = frames[1][2 * row * 64 + 2 * col]
        for k = 1, inside and 6 or 0 do
            frames[k] = {}
        end
        local layer, back = { [row * 32 + col] = 0 }, {}
        for k = 0, slices - 1 do
            local gx, gy = guide(c, at + (k + 1) / 8, v)
            local nextLayer, from, any = {}, {}, false
            local middle, ending = frames[2 * k + 1], frames[2 * k + 2]
            local work = 0
            for cell = 0, 575 do
                local cost = layer[cell]
                if cost then
                    work = work + 1
                    if work % 160 == 0 then
                        coroutine.yield()
                    end
                end
                if cost then
                    for _, s in ipairs(steps) do
                        local u, w = cell % 32 + s[1], math.floor(cell / 32) + s[2]
                        if u >= 0 and u < 32 and w >= 0 and w < 18 then
                            local to = w * 32 + u
                            local half = (2 * w - s[2]) * 64 + 2 * u - s[1]
                            local total = cost
                                + ((82 + u * 36 - gx) ^ 2 + (88 + w * 32 - gy) ^ 2) * 1e-5
                                + (s[1] ~= 0 and 0.1 or 0)
                                + (s[2] ~= 0 and 0.1 or 0)
                            if not ending[w * 128 + 2 * u] and not middle[half] and (not nextLayer[to] or total < nextLayer[to]) then
                                nextLayer[to], from[to], any = total, cell, true
                            end
                        end
                    end
                end
            end
            if not any then
                return nil
            end
            layer, back[k + 1] = nextLayer, from
            coroutine.yield()
        end
        local best
        for cell = 0, 575 do
            if layer[cell] and (not best or layer[cell] < layer[best]) then
                best = cell
            end
        end
        local path = { time = at }
        for k = slices, 1, -1 do
            path[k + 1] = { x = 82 + best % 32 * 36, y = 88 + math.floor(best / 32) * 32 }
            best = back[k][best]
        end
        path[1] = { x = px, y = py }
        return path
    end)
end

local period, latency = 1.5, 0.5
--- An independent check for tests: is there any way through at all?
-- Plans ahead in small pieces. Results switch at a fixed song time so frame
-- rate cannot change the score.
function O.plan(a, sim, v)
    local t = a.time
    if not a.job and t >= (a.planAt or a.from) then
        local at = a.planAt or a.from
        a.job, a.jobEnd, a.planAt = search(a, at, sim, v), at + latency, at + period
        a.jobResult = nil
    end
    if a.job then
        -- Four small slices per step finish well before the deadline.
        local slice = 0
        repeat
            slice = slice + 1
            if coroutine.status(a.job) ~= "dead" then
                local ok, lane = coroutine.resume(a.job)
                assert(ok, lane)
                a.jobResult = lane
            end
        until slice >= 4 and t < a.jobEnd or coroutine.status(a.job) == "dead"
        if t >= a.jobEnd then
            a.lane, a.job = a.jobResult, nil
            a.stats.lanes = (a.stats.lanes or 0) + 1
            a.stats.noLane = (a.stats.noLane or 0) + (a.lane and 0 or 1)
        end
    end
end
return O
