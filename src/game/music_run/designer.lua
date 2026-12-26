local Runtime = require("music_run.runtime")
local Orchestra = require("music_run.orchestra")
local pilot = require("music_run.pilot")
local Habits = require("music_run.habits")
-- The level designer. It drafts many versions of a level, judges them on paper,
-- lets simulated players try the best ones and repairs their weakest scenes.
-- The search is seeded by the song, so a recording always gets the same level.
-- Paused: dense levels make its trials take 20 to 30 seconds, and it does not know
-- the instruments of a scene yet. The default level starts at once instead.
local D = { version = 5, paused = true }
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

-- Hits per minute that suit each star, measured with the delayed pilot.
D.target = { 0.35, 0.6, 1, 1.7, 2.3 }
D.weights = { fit = 0.28, challenge = 0.27, shape = 0.15, variety = 0.15, recall = 0.15, care = 0.12 }
D.reasons = {
    fit = "machines match the instruments",
    challenge = "difficulty close to its stars",
    shape = "hardest where the song peaks",
    variety = "more variety between scenes",
    recall = "returning phrases return to their machine",
    care = "the machine that catches you comes early and calm",
}
local order = { "fit", "challenge", "shape", "variety", "recall", "care" }
local pilots = { { delay = 0.15, x = 640, y = 360 }, { delay = 0.25, x = 305, y = 215 }, { delay = 0.33, x = 940, y = 400 } }
-- Finalists also meet players they were not selected for.
local jury = { { delay = 0.3, x = 640, y = 520 }, { delay = 0.2, x = 900, y = 210 }, { delay = 0.36, x = 420, y = 480 } }

local function mean(c, key, from, to)
    local f, sum, n = c.features[key] or {}, 0, 0
    for i = 1 + math.floor(from * c.fps), math.ceil(to * c.fps) do
        sum, n = sum + (f[i] or 0), n + 1
    end
    return sum / math.max(1, n)
end

--- How well each machine suits each scene, from the layers that stand out there.
local function study(c)
    local plan, table_ = c.plan, {}
    local all = {}
    for _, k in ipairs({ "drums", "bass", "vocals", "other", "hat" }) do
        all[k] = mean(c, k, plan.start, plan.finish) + 0.02
    end
    for i, s in ipairs(plan.slots) do
        local x = {}
        for k, usual in pairs(all) do
            x[k] = mean(c, k, s.time, s.stop) / usual
        end
        local lead, light = 0.65 * x.vocals + 0.35 * x.other, 0.5 * (x.vocals + x.hat)
        local top = math.max(x.drums, x.bass, lead, x.other, light)
        local low = math.min(x.drums, x.bass, lead, x.other, light)
        local function part(v)
            return (v - low) / math.max(0.12, top - low)
        end
        local before = plan.slots[i - 1]
        table_[i] = {
            drumkit = part(x.drums),
            equalizer = part(x.bass),
            turntable = part(lead),
            strings = part(x.other),
            lasers = part(light),
            rush = clamp(s.heat + 1.5 * (s.heat - (before and before.heat or s.heat)), 0, 1),
            cover = clamp(0.5 * s.heat + 0.5 * part(x.drums), 0, 1),
            spot = clamp(0.6 * (1 - s.heat) + 0.4 * part(x.vocals), 0, 1),
        }
    end
    return table_
end

--- Everything that can be judged without playing.
local function judge(design, slots, fits, weak)
    local fit, weight, fresh, changes, pairsSeen, returned, same = 0, 0, 0, 0, {}, 0, 0
    local home, known, crowded = {}, {}, 0
    for i, s in ipairs(slots) do
        local g = design.scenes[i]
        local name = g.special or g.machine
        local w = 0.4 + s.heat
        fit, weight = fit + w * (fits[i][name] or 0), weight + w
        local before = design.scenes[i - 1]
        if before then
            changes = changes + 1
            local old = before.special or before.machine
            fresh = fresh + (name ~= old and 0.7 or 0) + (g.guest ~= before.guest and 0.3 or 0)
        end
        -- One new idea at a time.
        local new = (known[name] and 0 or 1) + (g.guest ~= "none" and not g.special and not known[g.guest] and 1 or 0)
        crowded = crowded + (i > 1 and new > 1 and 1 or 0)
        known[name] = true
        known[g.guest] = known[g.guest] or not g.special
        pairsSeen[name .. g.guest] = true
        if not g.special then
            if home[s.id] then
                returned, same = returned + 1, same + (home[s.id] == g.machine and 1 or 0)
            else
                home[s.id] = g.machine
            end
        end
    end
    local kinds = 0
    for _ in pairs(pairsSeen) do
        kinds = kinds + 1
    end
    local count = math.max(1, #slots)
    -- A machine this player struggles with should first appear in a calm scene.
    local care
    for i, s in ipairs(slots) do
        if weak and not care and not design.scenes[i].special and design.scenes[i].machine == weak then
            care = clamp(1.2 - s.heat - 0.5 * (i - 1) / count, 0, 1)
        end
    end
    return {
        care = weak and (care or 0.6) or nil,
        fit = fit / math.max(0.01, weight),
        variety = clamp(0.6 * fresh / math.max(1, changes) + 0.4 * math.min(1, kinds / math.min(count, 6)) - 0.25 * crowded, 0, 1),
        recall = returned > 0 and same / returned or 1,
    }
end

local function total(s)
    local sum, all = 0, 0
    for k, w in pairs(D.weights) do
        if s[k] then
            sum, all = sum + w * s[k], all + w
        end
    end
    return sum / all
end

--- One simulated player finishes one draft. Returns the hits per scene. With
-- `person`, every hit weighs as much as that machine troubles the real player.
function D.run(c, design, p, person)
    if c.plan.design ~= design then
        Runtime.redesign(c, design)
    end
    local plan, hits = c.plan, {}
    for i = 1, #plan.slots do
        hits[i] = 0
    end
    pilot(c, "human", {
        delay = p.delay,
        x = p.x,
        y = p.y,
        onhit = function(game, n)
            local scene = Orchestra.scene(plan, math.min(game.time, plan.finish - 0.01))
            if scene then
                hits[scene.slot.index] = hits[scene.slot.index] + n * (person and person[Habits.source(game.source)] or 1)
            end
        end,
    })
    return hits
end

--- Add new runs to what is already known about a draft and grade it again.
local function grade(c, d, runs)
    local plan, s, sum, calm = c.plan, d.score, 0, 0
    s.hits, s.runs = s.hits or {}, (s.runs or 0) + #runs
    for i, slot in ipairs(plan.slots) do
        s.hits[i] = s.hits[i] or 0
        for _, hits in ipairs(runs) do
            s.hits[i] = s.hits[i] + hits[i]
        end
        -- A hit in a calm scene is worse than one at the peak.
        sum, calm = sum + s.hits[i], calm + s.hits[i] * clamp(1.15 - 1.3 * slot.heat, 0, 1)
    end
    local target = D.target[plan.profile.difficulty]
    s.rate = 60 * sum / s.runs / (plan.finish - plan.start)
    s.challenge = clamp(1 - math.abs(s.rate - target) / math.max(0.9, target), 0, 1)
    s.shape = sum > 0 and clamp(1 - calm / sum, 0, 1) or 0.5
    d.value = total(s)
end

local function copy(design)
    local list = {}
    for i, g in ipairs(design.scenes) do
        list[i] = { machine = g.machine, guest = g.guest, special = g.special, mirror = g.mirror }
    end
    return { scenes = list }
end

--- Read the default level as the first draft.
local function original(slots, cast)
    local scenes = {}
    for i, s in ipairs(slots) do
        scenes[i] = { machine = s.special and cast[1] or s.machine, guest = s.guest or "none", special = s.special, mirror = false }
    end
    return { scenes = scenes }
end

function D.fingerprint(c)
    local p = c.plan
    return string.format("%d:%d:%d:%.2f:%.2f:%d", D.version, p.version or p.profile.version, p.profile.difficulty, p.start, p.finish, #p.slots)
end

function D.file(c)
    return "design18-" .. c.audioId .. (c.plan.bossStage and "-stage" or "") .. ".json"
end

--- A stored design must fit this exact level before it may be used.
function D.valid(c, saved)
    if type(saved) ~= "table" or saved.fingerprint ~= D.fingerprint(c) or type(saved.design) ~= "table" then
        return false
    end
    local scenes = saved.design.scenes
    if type(scenes) ~= "table" or #scenes ~= #c.plan.slots then
        return false
    end
    local machines, guests = {}, { none = true }
    for _, name in ipairs(c.plan.cast) do
        machines[name] = true
    end
    for _, name in ipairs(select(2, Orchestra.choices(c.plan))) do
        guests[name] = true
    end
    local kinds = {}
    for _, kind in ipairs(c.plan.kinds) do
        kinds[kind] = true
    end
    for _, g in ipairs(scenes) do
        local special = type(g) == "table" and g.special
        if type(g) ~= "table" or not machines[g.machine] or not guests[g.guest] or special and not kinds[special] then
            return false
        end
    end
    return true
end

--- Search for the best level. `report` hears about every step and answers "end"
-- when time is short or "quit" when nobody waits. `options.play` may run the
-- { design, player } jobs elsewhere, as long as it returns them in order.
function D.search(c, report, options)
    options = options or {}
    report = report or function() end
    local play = options.play
        or function(jobs)
            local list = {}
            for i, job in ipairs(jobs) do
                list[i] = D.run(c, job[1], job[2], options.person)
            end
            return list
        end
    local slots = c.plan.slots
    local cast, guests = Orchestra.choices(c.plan)
    local fits, seed = study(c), 7
    local weak = options.person and Habits.weakest(options.person, cast)
    for i = 1, #(c.audioId or "") do
        seed = (seed * 31 + c.audioId:byte(i)) % 2147483647
    end
    local function roll(n)
        seed = (seed * 16807) % 2147483647
        return 1 + seed % n
    end
    -- Long levels take longer to play, so they get fewer trials.
    local budget = clamp(math.floor(1500 / (c.plan.finish - c.plan.start)), 5, 12)
    local trials = options.trials or math.floor(budget / 2)
    local repairs = options.repairs or budget - trials
    local home = {}
    --- Put every special scene the song owns somewhere it is allowed.
    local function stage(design)
        local taken = {}
        for i in ipairs(slots) do
            design.scenes[i].special = nil
        end
        local list = { c.plan.kinds[1], c.plan.kinds[2] }
        if #slots >= 9 and list[1] == "rush" then
            list[#list + 1] = "rush"
        end
        for _, kind in ipairs(list) do
            local free = {}
            for i, s in ipairs(slots) do
                if s.allows[kind] and not taken[i - 1] and not taken[i] and not taken[i + 1] then
                    free[#free + 1] = i
                end
            end
            if #free > 0 then
                local i = free[roll(#free)]
                design.scenes[i].special, taken[i] = kind, true
            end
        end
    end
    local function change(design, i)
        local g, s = design.scenes[i], slots[i]
        if s.fixed then
            return
        end
        -- Suited machines are proposed more often, but not only them.
        local a, b = cast[roll(#cast)], cast[roll(#cast)]
        g.machine = fits[i][a] >= fits[i][b] and a or b
        if home[s.id] and roll(3) > 1 then
            g.machine = home[s.id]
        end
        g.guest = guests[roll(#guests)]
        g.mirror = roll(2) == 1
    end
    local function draw()
        local design = copy(options.first)
        home = {}
        for i, s in ipairs(slots) do
            change(design, i)
            home[s.id] = home[s.id] or design.scenes[i].machine
        end
        stage(design)
        return design
    end
    options.first = original(slots, cast)
    local drafts, tried, seen = {}, {}, {}
    local function key(design)
        local list = {}
        for i, g in ipairs(design.scenes) do
            list[i] = (g.special or g.machine) .. g.guest .. tostring(g.mirror)
        end
        return table.concat(list, "|")
    end
    local count = 0
    local function add(design)
        count = count + 1
        local k = key(design)
        if seen[k] then
            return
        end
        seen[k] = true
        local d = { design = design, score = judge(design, slots, fits, weak), number = count }
        d.paper = total(d.score)
        return d
    end
    local plays = 0
    local function rank()
        table.sort(tried, function(a, b)
            return a.value > b.value or a.value == b.value and a.number < b.number
        end)
    end
    local function try(list, players)
        local jobs = {}
        for _, d in ipairs(list) do
            for _, p in ipairs(players) do
                jobs[#jobs + 1] = { d.design, p }
            end
        end
        local results = play(jobs)
        if not results then
            return "quit"
        end
        plays = plays + #jobs
        local answer
        for i, d in ipairs(list) do
            local runs = {}
            for k = 1, #players do
                runs[k] = results[(i - 1) * #players + k]
            end
            grade(c, d, runs)
            if players == jury then
                d.final = true
            else
                tried[#tried + 1] = d
            end
            rank()
            answer = report(count, #tried, d.value, tried[1].value, d.final) or answer
        end
        return answer
    end
    local first = add(options.first)
    for _ = 1, options.drafts or 120 do
        drafts[#drafts + 1] = add(draw())
    end
    table.sort(drafts, function(a, b)
        return a.paper > b.paper or a.paper == b.paper and a.number < b.number
    end)
    local batch = { first }
    for i = 1, math.min(#drafts, trials) do
        batch[#batch + 1] = drafts[i]
    end
    local stopped = try(batch, pilots)
    -- Repair the scene that is farthest from what its heat asks for.
    local function repair(round)
        local base = tried[1 + (round - 1) % math.min(3, #tried)]
        local worst, most, heat = nil, -1, 0
        for _, s in ipairs(slots) do
            heat = heat + s.heat
        end
        local hurt = D.target[c.plan.profile.difficulty] * #pilots * (c.plan.finish - c.plan.start) / 60
        for i, s in ipairs(slots) do
            local gap = math.abs(base.score.hits[i] - hurt * s.heat / heat) + 0.1 * roll(5)
            if not s.fixed and gap > most then
                worst, most = i, gap
            end
        end
        if not worst then
            return
        end
        local design = copy(base.design)
        home = {}
        change(design, worst)
        if design.scenes[worst].special and roll(2) == 1 then
            stage(design)
        end
        return add(design)
    end
    -- Rounds have a fixed size, so the result does not depend on the computer.
    for from = 1, repairs, 4 do
        batch = {}
        for round = from, math.min(repairs, from + 3) do
            batch[#batch + 1] = not stopped and repair(round) or nil
        end
        stopped = #batch > 0 and try(batch, pilots) or stopped
    end
    local finalists = {}
    for i = 1, stopped == "quit" and 0 or math.min(3, #tried) do
        finalists[i] = tried[i]
    end
    if #finalists > 0 then
        try(finalists, jury)
    end
    rank()
    local best = tried[1]
    for _, d in ipairs(tried) do
        if d.final then
            best = d
            break
        end
    end
    local why, gain = "fit", -1
    for _, k in ipairs(order) do
        local g = best.score[k] and D.weights[k] * (best.score[k] - (best == first and 0 or first.score[k])) or -1
        if g > gain + 1e-9 then
            why, gain = k, g
        end
    end
    local score = {}
    for _, k in ipairs(order) do
        score[k] = best.score[k]
    end
    Runtime.redesign(c, best.design)
    -- Records belong to one design, so a new one starts a new list.
    local mark = 7
    for ch in key(best.design):gmatch(".") do
        mark = (mark * 31 + ch:byte()) % 2147483647
    end
    return {
        person = options.person,
        mark = options.person and mark or nil,
        fingerprint = D.fingerprint(c),
        design = best.design,
        drafts = count,
        played = #tried,
        plays = plays,
        number = best.number,
        value = best.value,
        first = first.value,
        rate = best.score.rate,
        score = score,
        why = D.reasons[why],
    }
end
return D
