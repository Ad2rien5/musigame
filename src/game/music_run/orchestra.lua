local balance = require("music_run.balance")
-- Each stem plays one weapon. Volleys are born on that stem's own attacks, and
-- a moving lane is carved through them so density never has to cancel a beat.
local O = { stems = { "kick", "snare", "hat", "bass", "keys", "vocals" } }
local B = require("music_run.barrage")
local sin, cos, pi = math.sin, math.cos, math.pi
local atan = math.atan2 or math.atan
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

--- Attack times of one feature layer, snapped to a beat that is within 50 ms.
function O.onsets(c, key, beats, gap)
    local f = c.features[key] or {}
    local list, j, last = {}, 1, -1
    for i = 3, #f - 1 do
        local x = f[i]
        if x > 0.22 and x >= f[i - 1] and x > f[i + 1] and x - math.min(f[i - 1], f[i - 2]) > 0.12 then
            local t = (i - 1) / c.fps
            while beats[j + 1] and math.abs(beats[j + 1] - t) <= math.abs(beats[j] - t) do
                j = j + 1
            end
            if beats[j] and math.abs(beats[j] - t) <= 0.05 then
                t = beats[j]
            end
            if t - last >= gap then
                list[#list + 1] = { time = t, power = x }
                last = t
            end
        end
    end
    return list
end

local gaps = { kick = 0.2, snare = 0.2, hat = 0.11 }
local kinds = { kick = "rings", snare = "side", hat = "crystal", bass = "spiral", keys = "butterfly" }
local solos = { "gate", "flow", "tiles", "ring", "beam" }

function O.compose(c, plan, v)
    local events, parts, beats = {}, plan.parts, plan.beats
    local lastRest = plan.start
    for i, p in ipairs(parts) do
        local prev = parts[i - 1]
        if prev and prev.peak and not p.peak and p.time - lastRest >= 10 then
            p.restUntil = p.time + balance.recovery
            lastRest = p.time
        end
        -- A short hush makes the first hit of a peak land.
        if prev and p.peak and not prev.peak then
            prev.hush = p.time - 0.5
            p.opening = true
        end
    end
    local function part(t)
        for i = #parts, 1, -1 do
            if t >= parts[i].time - 0.001 then
                return parts[i]
            end
        end
    end
    local function add(t, voice, power, extra)
        if t < plan.start + 1.6 or t >= plan.finish - 0.3 then
            return
        end
        local p = part(t)
        if (p.restUntil and t < p.restUntil) or (p.hush and t >= p.hush) or v(c, "energy", t) < 0.025 then
            return
        end
        local q = {
            stem = voice,
            pattern = kinds[voice],
            motion = "Pulse",
            time = t,
            launchTime = t,
            impactTime = t,
            warningTime = t - balance.charge,
            phase = p,
            phrase = p.id,
            visit = p.visit,
            power = power,
            musicSource = voice,
            accent = voice,
        }
        for k, x in pairs(extra or {}) do
            q[k] = x
        end
        events[#events + 1] = q
        return q
    end
    for _, voice in ipairs({ "kick", "snare", "hat" }) do
        for _, o in ipairs(O.onsets(c, voice, beats, gaps[voice])) do
            local kick = math.max(v(c, "kick", o.time), v(c, "kick", o.time + 0.04))
            local snare = math.max(v(c, "snare", o.time), v(c, "snare", o.time + 0.04))
            -- Drum bands bleed into each other. The dominant one owns the hit.
            if not (voice == "kick" and kick < 0.6 * snare or voice == "snare" and snare < 0.75 * kick) then
                add(o.time, voice, o.power)
            end
        end
    end
    -- Piano or guitar carries phrases that have no drums to answer.
    local drums = {}
    for _, q in ipairs(events) do
        drums[q.phase] = (drums[q.phase] or 0) + 1
    end
    for _, o in ipairs(O.onsets(c, "other", beats, 0.36)) do
        local p = part(math.max(plan.start, o.time))
        if (drums[p] or 0) < 1.2 * (p.stop - p.time) then
            add(o.time, "keys", o.power)
        end
    end
    local bars, d = c.downbeats or {}, 1
    local soloAt = plan.start + 4
    for i, t in ipairs(beats) do
        local p = t >= plan.start and t < plan.finish and part(t)
        if p then
            while bars[d] and bars[d] < t - 0.055 do
                d = d + 1
            end
            local downbeat = bars[d] and math.abs(bars[d] - t) < 0.055 or #bars == 0 and i % 4 == 1
            local bass = v(c, "bass", t)
            if bass > 0.4 and (p.peak or i % 2 == 0) then
                add(t, "bass", bass)
                local after = beats[i + 1]
                if p.peak and after and after - t < 0.9 then
                    add((t + after) / 2, "bass", bass)
                end
            end
            if p.opening and not p.opened then
                p.opened = true
                add(t, "kick", 1, { pattern = "nova" })
            elseif not p.peak and downbeat and t >= soloAt then
                -- Quiet phrases have room for one readable wall. Voices carve the corridor.
                local voice = v(c, "vocals", t) > 0.35
                local kind = voice and p.id % 2 == 0 and "flow" or solos[1 + (p.id + p.visit) % #solos]
                local launch = t - ((kind == "gate" or kind == "ring") and 0.9 or 0)
                add(t, "solo", 1, {
                    pattern = kind,
                    time = launch,
                    launchTime = launch,
                    warningTime = launch - balance.warning,
                    musicSource = voice and "vocals" or "downbeat",
                    accent = voice and "vocals" or "downbeat",
                })
                soloAt = t + 9
            end
        end
    end
    table.sort(events, function(a, b)
        if a.warningTime ~= b.warningTime then
            return a.warningTime < b.warningTime
        end
        return a.pattern < b.pattern
    end)
    -- Counting inside a phrase makes a returning phrase replay its own shapes.
    local counts = {}
    for i, q in ipairs(events) do
        local key = q.phase.time .. q.stem
        q.step = counts[key] or 0
        counts[key] = q.step + 1
        q.scored = i % 4 == 0 or q.stem == "solo"
    end
    return events
end

-- Distance along a ray until a shot has left the visible arena.
local function exit(b)
    local s = math.huge
    if b.dx ~= 0 then
        s = math.min(s, ((b.dx > 0 and 1232 or 48) - b.x) / b.dx)
    end
    if b.dy ~= 0 then
        s = math.min(s, ((b.dy > 0 and 664 or 56) - b.y) / b.dy)
    end
    return math.max(0, s)
end

function O.live(a, t, v)
    local n = 0
    local clock = v(a.chart, "flowClock", t)
    for _, e in ipairs(a.active) do
        if e.stem then
            for _, b in ipairs(e.shots) do
                if clock < b.out then
                    n = n + 1
                end
            end
        else
            n = n + #(e.shots or {})
        end
    end
    return n
end

--- Build one volley at charge time. Aim is locked here and never updated.
function O.volley(a, q, v)
    local c, p, d, t = a.chart, a.player, a.director, q.time
    local phase, boss = q.phase, c.plan.profile.boss
    local rank = phase.difficulty
    local density = (0.24 + 0.085 * (rank - 1))
        * (phase.peak and 1 or 0.3 + 0.45 * phase.norm)
        * (0.75 + 0.35 * q.power)
        * (d.recovery and 0.55 or 1)
    local e = {
        kind = q.pattern,
        stem = q.stem,
        barrage = true,
        motion = "Pulse",
        time = t,
        impactTime = t,
        launchTime = t,
        warningTime = q.warningTime,
        shots = {},
        grazed = {},
        accent = q.stem,
        musicSource = q.stem,
        phase = phase,
        scored = q.scored,
    }
    local base = (balance.voice + 9 * rank) * (0.8 + 0.2 * phase.speed)
    local side = (q.phrase or 0) % 2 == 0 and 1 or -1
    local x, y = B.boss(c, t, v)
    local function add(sx, sy, angle, speed)
        if (sx - p.x) ^ 2 + (sy - p.y) ^ 2 > 150 ^ 2 then
            e.shots[#e.shots + 1] =
                { x = sx, y = sy, dx = cos(angle), dy = sin(angle), speed = math.min(speed, balance.speed) }
        end
    end
    local function count(n, low)
        return math.max(low, math.floor(n * density + 0.5))
    end
    if q.pattern == "nova" then
        local n = count(34, 12)
        for j = 1, n do
            add(x, y, pi * (j - 0.5) / n, base * (j % 2 == 0 and 1.15 or 0.8))
        end
    elseif q.stem == "kick" then
        local n = count(13, 4)
        -- Every fourth ring points at the player. The others straddle them.
        local aim = atan(p.y - y, p.x - x) + (q.step % 4 == 0 and 0 or pi / n / 2)
        for j = 0, n - 1 do
            local gap = boss == "Architect" and j % 4 == 3
            local speed = base
                * (
                    boss == "Storm" and (j % 2 == 0 and 1.12 or 0.88)
                    or boss == "Phantom" and 0.86 + 0.28 * j / n
                    or 1
                )
            if not gap then
                add(x, y, (aim + j * pi / n) % pi, speed)
            end
        end
    elseif q.stem == "snare" then
        local n = count(6, 2)
        for s = -1, 1, 2 do
            local sx, sy = B.wing(s, t)
            local aim = atan(p.y - sy, p.x - sx)
            for j = 1, n do
                add(sx, sy, aim + ((j - 0.5) / n - 0.5) * 1.5, base * 1.08)
            end
        end
    elseif q.stem == "keys" then
        local n = count(16, 4)
        local aim = atan(p.y - y, p.x - x) + side * ((q.step % 5) - 2) * 0.13
        for j = 1, n do
            local u = (j - 0.5) / n - 0.5
            add(x, y, aim + 1.7 * u, base * (0.85 + 0.5 * u * u))
        end
    elseif q.stem == "hat" then
        local n = count(4, 1)
        for j = 0, n - 1 do
            local u = (0.31 * (q.phrase or 0) + side * q.step * 0.083 + j / n) % 1
            add(76 + 1128 * u, 66, pi / 2 + 0.1 * side, base * 1.12)
        end
    else
        local n = count(5, 1)
        local turn = side * q.step * (0.17 + 0.16 * q.power)
        for j = 0, n - 1 do
            add(x, y, (turn + j * pi / n) % pi, base * 0.92)
        end
    end
    return e
end

--- Remove shots that would close the lane, then fix the volley's lifetime.
function O.carve(a, e, v, cap)
    local c, lane = a.chart, a.lane
    local origin = v(c, "flowClock", e.time)
    local width = balance.lane[e.phase.difficulty] + (a.director.recovery and 12 or 0)
    local kept, far, limit = {}, 0, (#c.features.flowClock - 1) / c.fps
    for _, b in ipairs(e.shots) do
        local out = exit(b) / b.speed
        local blocked = #kept >= cap
        if lane and not blocked then
            for k = 0, 2 * (#lane - 1) do
                local t = lane.time + k / 16
                if t >= e.time then
                    local age = v(c, "flowClock", math.min(t, limit)) - origin
                    if age > out then
                        break
                    end
                    local i = math.floor(k / 2) + 1
                    local u, w = lane[i], lane[i + k % 2]
                    local x, y = (u.x + w.x) / 2, (u.y + w.y) / 2
                    if (b.x + b.dx * b.speed * age - x) ^ 2 + (b.y + b.dy * b.speed * age - y) ^ 2 < width ^ 2 then
                        blocked = true
                        break
                    end
                end
            end
        end
        if not blocked then
            b.out = origin + out
            far = math.max(far, b.out)
            kept[#kept + 1] = b
        end
    end
    e.shots = kept
    local i = math.floor(e.time * c.fps) + 1
    while c.features.flowClock[i + 1] and c.features.flowClock[i] < far do
        i = i + 1
    end
    e.stop = i / c.fps
    e.endTime, e.life = e.stop, e.stop - e.time
    return #kept > 0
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
        for k = 1, slices * 2 do
            local t, frame = at + k / 16, {}
            for _, e in ipairs(list) do
                if t >= e.time and t <= e.stop then
                    frame[#frame + 1] = { kind = e.kind, h = sim.shape(c, e, t, true) }
                end
            end
            frames[k] = frame
            if k % 4 == 0 then
                coroutine.yield()
            end
        end
        local function clear(k, x, y)
            for _, g in ipairs(frames[k]) do
                if sim.danger(g.kind, g.h, x, y, 12) then
                    return false
                end
            end
            return true
        end
        local path, dead, budget = { { x = px, y = py } }, {}, 1500
        local function visit(k, col, row)
            if k == slices then
                return true
            end
            local key = k * 576 + row * 32 + col
            if dead[key] or budget <= 0 then
                return false
            end
            dead[key] = true
            budget = budget - 1
            if budget % 60 == 0 then
                coroutine.yield()
            end
            local gx, gy = guide(c, at + (k + 1) / 8, v)
            local here = path[k + 1]
            local options = {}
            for i, s in ipairs(steps) do
                local u, w = col + s[1], row + s[2]
                if u >= 0 and u < 32 and w >= 0 and w < 18 then
                    local x, y = 82 + u * 36, 88 + w * 32
                    local far = (x - here.x) ^ 2 + (y - here.y) ^ 2
                    if far <= (430 / 8) ^ 2 then
                        options[#options + 1] =
                            { u = u, w = w, x = x, y = y, i = i, cost = (x - gx) ^ 2 + (y - gy) ^ 2 }
                    end
                end
            end
            table.sort(options, function(m, n)
                return m.cost < n.cost or m.cost == n.cost and m.i < n.i
            end)
            for _, o in ipairs(options) do
                if
                    clear(2 * k + 1, (o.x + here.x) / 2, (o.y + here.y) / 2)
                    and clear(2 * k + 2, o.x, o.y)
                then
                    path[k + 2] = o
                    if visit(k + 1, o.u, o.w) then
                        return true
                    end
                end
            end
            return false
        end
        local ok = visit(0, clamp(math.floor((px - 64) / 36), 0, 31), clamp(math.floor((py - 72) / 32), 0, 17))
        path.time = at
        return ok and path or nil
    end)
end

local period, latency = 0.75, 0.4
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
        repeat
            if coroutine.status(a.job) ~= "dead" then
                local ok, lane = coroutine.resume(a.job)
                assert(ok, lane)
                a.jobResult = lane
            end
        until t < a.jobEnd or coroutine.status(a.job) == "dead"
        if t >= a.jobEnd then
            a.lane, a.job = a.jobResult, nil
            -- A wall that has only been announced can still be called off.
            for i = #a.active, 1, -1 do
                local e = a.active[i]
                if not a.lane and e.solo and t < e.time then
                    table.remove(a.active, i)
                end
            end
            a.stats.lanes = (a.stats.lanes or 0) + 1
            a.stats.noLane = (a.stats.noLane or 0) + (a.lane and 0 or 1)
        end
    end
end
return O
