local Machines = require("music_run.machines")
local Shots = require("music_run.shots")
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

local function stage(plan, list)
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
        local cut = now - start >= 12 and after ~= before or now - start >= 19
        if not list[i] or cut and left >= 10 then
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

function O.compose(c, plan, v)
    local list = bars(c, plan)
    if #list == 0 then
        plan.scenes = {}
        return {}
    end
    local star = plan.profile.difficulty
    local scenes, events, seen = stage(plan, list), {}, {}
    local cast, ladder, rung, previous = Machines.cast(plan.profile), Machines.ladder[star], 0, nil
    plan.cast = cast
    -- Shots may only split or bend on a beat or halfway between two.
    local function bend(t, scene)
        for i, x in ipairs(plan.beats) do
            local half = plan.beats[i + 1] and (x + plan.beats[i + 1]) / 2 or x
            for _, at in ipairs({ x, half }) do
                if at >= t + 0.5 then
                    return at < math.min(t + 1.1, scene.clear) and at or nil
                end
            end
        end
    end
    -- Beat one leans to the kick, the backbeat to the snare, the rest to the hats.
    local function drum(o)
        local at = o.index % 1 > 0 and "hat" or o.index % 2 == 1 and "kick" or "snare"
        local best, score
        for _, k in ipairs({ "kick", "snare", "hat" }) do
            local n = v(c, k, o.time) + (k == at and 0.35 or 0)
            if not score or n > score then
                best, score = k, n
            end
        end
        return best
    end
    local function support(scene, at, cue)
        cue.machine, cue.scene, cue.phase, cue.star = scene.machine, scene, scene.phase, star
        cue.time, cue.launchTime, cue.impactTime, cue.warningTime = at, at, at, at - 0.9
        cue.support, cue.pattern = true, scene.guest
        events[#events + 1] = cue
    end
    for number, scene in ipairs(scenes) do
        local p = scene.phase
        -- A returning phrase brings its attack back in a stronger form.
        local role = seen[p.id]
        if number == #scenes and number > 1 then
            role = { machine = cast[1], twist = Machines.finale[star], visits = 0 }
        elseif not role or role == previous then
            rung = rung + 1
            local idea = ladder[1 + (rung - 1) % #ladder]
            role = { machine = cast[idea[1]], twist = idea[2], visits = 0 }
            seen[p.id] = role
        end
        role.visits = role.visits + 1
        scene.machine, scene.visit, scene.twist, previous = role.machine, role.visits, role.twist, role
        local guest = Machines.guests[role.twist] and role.twist
        scene.guest, scene.minions = guest or nil, guest == "tweeter" and (star > 3 and 2 or 1) or 0
        local canon = star == 5 or star >= 3 and p.peak
        local unit, step, last = 0, 0, scene.time
        local final
        for b = 2, #scene.bars - 1, canon and 1 or 2 do
            local bar, call = scene.bars[b], scene.bars[b - 1]
            local grow = (b - 1) / math.max(1, #scene.bars - 2)
            local force = clamp(0.3 * grow + 0.2 * number / #scenes + 0.3 * p.norm + (p.peak and 0.2 or 0) + 0.08 * (scene.visit - 1), 0, 1)
            local count = unit == 0 and 2 or force > 0.55 and 4 or 3
            if guest then
                count = 2
            end
            local taken = {}
            for i, o in ipairs(rhythm(c, bar, star, count, v, scene.machine == "equalizer" and 0.5 or 0)) do
                step = step + 1
                local lead = call.beats[math.floor(o.index)] or call.beats[#call.beats]
                if o.index % 1 > 0 then
                    lead = lead + o.time - bar.beats[math.floor(o.index)]
                end
                lead = math.min(lead, o.time - 0.9)
                final = {
                    machine = scene.machine,
                    scene = scene,
                    phase = p,
                    star = star,
                    force = force,
                    unit = unit,
                    step = step,
                    first = i == 1,
                    wait = o.time - last,
                    time = o.time,
                    launchTime = o.time,
                    impactTime = o.time,
                    warningTime = lead,
                    pattern = scene.machine,
                    power = o.power,
                    drum = drum(o),
                    twist = not guest and scene.twist or nil,
                }
                if final.twist == "split" or final.twist == "turn" then
                    final.turn = bend(o.time, scene)
                end
                taken[#taken + 1] = o.time
                last = o.time
                events[#events + 1] = final
            end
            -- A swarm lives for four bars and bursts on a downbeat.
            if guest == "swarm" and (b - 2) % 4 == 0 then
                local last = scene.bars[math.min(b + 3, #scene.bars)].time
                if last - bar.time > 2.5 then
                    support(scene, bar.time, { minion = 1, burst = last })
                end
            -- Others answer in the widest hole the machine leaves in the bar.
            elseif guest and guest ~= "swarm" then
                local at, room = nil, 0.3
                for _, t in ipairs(bar.beats) do
                    local free = math.huge
                    for _, x in ipairs(taken) do
                        free = math.min(free, math.abs(x - t))
                    end
                    if free > room and t < scene.rest then
                        at, room = t, free
                    end
                end
                if at then
                    support(scene, at, { minion = 1 + unit % math.max(1, scene.minions) })
                end
            end
            unit = unit + 1
        end
        if final then
            final.last = true
        end
    end
    table.sort(events, function(a, b)
        if a.warningTime ~= b.warningTime then
            return a.warningTime < b.warningTime
        end
        return a.time < b.time
    end)
    plan.scenes = scenes
    return events
end

function O.scene(plan, t)
    for _, s in ipairs(plan.scenes or {}) do
        if t < s.stop then
            return s
        end
    end
end

function O.live(a, t, v)
    local n, clock = 0, v(a.chart, "flowClock", t)
    for _, e in ipairs(a.active) do
        if e.shots and e.time <= t then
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
--- Plan ahead in small pieces. Results switch at a fixed song time so frame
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
            -- Last resort. Thin attacks that have only been announced.
            if not a.lane then
                for _, e in ipairs(a.active) do
                    if e.machine and e.shots and t < e.time and not e.thinned and not e.homing then
                        Machines.thin(e)
                    end
                end
            end
            a.stats.lanes = (a.stats.lanes or 0) + 1
            a.stats.noLane = (a.stats.noLane or 0) + (a.lane and 0 or 1)
        end
    end
end
return O
