local balance = require("music_run.balance")
local Risk = require("music_run.risk")
local Report = require("music_run.report")
-- The AI that answers the player. It watches the first part of every scene. Just
-- before the second one it asks a trained tree how likely a hit is for each of
-- its choices and takes one, so the pattern changes in front of the player. It
-- never touches the song: the moments of the shots, the order of the scenes and
-- the drops stay as they were written.
local C = { version = 7, file = "coach18.json" }
C.choices = { "calm", "plain", "grow", "hunt" }
local machines = { "turntable", "drumkit", "equalizer", "strings", "lasers" }
local modes = { easy = 1, normal = 2, hell = 3 }
local min, max = math.min, math.max

-- What the tree gets to see, in this order. The first four are the scene as written.
C.inputs = {
    "gap",
    "speed",
    "level",
    "aims",
    "star",
    "heat",
    "chorus",
    "mode",
    "length",
    "visit",
    "hits before",
    "hits earlier",
    "hits by this pattern",
    "hits per minute",
    "lives",
    "time since a hit",
    "close shots",
    "waiting",
    "at the edge",
    "turntable",
    "drumkit",
    "equalizer",
    "strings",
    "lasers",
}

--- `options`: the model, the habits of the player from earlier runs, and `fixed`,
-- which stops the AI from changing how hard a scene is. `force` names a choice or
-- picks one, for tests and training.
function C.new(options)
    options = options or {}
    return {
        model = options.model,
        ratios = options.ratios or {},
        fixed = options.fixed,
        force = options.force,
        picks = {},
    }
end

--- After a checkpoint the scenes that are played again are decided again.
-- What the player went through stays known.
function C.rewind(coach, plan, start, marks)
    coach.past, coach.spot = coach.past or {}, nil
    for _, x in ipairs(marks or {}) do
        if x.time >= start and (x.kind == "hit" or x.kind == "rescue") then
            coach.past[x.source] = (coach.past[x.source] or 0) + 1
        end
    end
    for i, s in ipairs(plan.scenes) do
        if s.time >= start - 0.1 then
            coach.picks[i] = nil
        end
    end
end

--- The bar where the pattern turns, which is where an answer of the AI begins.
-- Rests and scenes of one bar have none.
function C.turn(scene)
    return not scene.special and scene.parts and scene.parts[2] and scene.parts[2].time or nil
end

--- Remember since when the player has not left a place, and decide in time.
function C.watch(a, scene)
    local p, spot, rule = a.player, a.coach.spot, balance.coach
    if
        not scene
        or scene.special
        or not spot
        or (p.x - spot.x) ^ 2 + (p.y - spot.y) ^ 2 > rule.place ^ 2
    then
        a.coach.spot = { x = p.x, y = p.y, time = a.time }
    end
    local turn = scene and C.turn(scene)
    if turn and a.time >= turn - rule.lead then
        C.pick(a, scene)
    end
end

local function between(a, from, to, source)
    local n = 0
    for _, x in ipairs(a.memory.marks or {}) do
        if
            (x.kind == "hit" or x.kind == "rescue")
            and x.time >= from
            and x.time < to
            and (not source or x.source == source)
        then
            n = n + 1
        end
    end
    return n
end

--- Everything the AI knows about the player when it decides.
function C.look(a, scene)
    local scenes, coach, t = a.chart.plan.scenes, a.coach, a.time
    local before, earlier = scenes[scene.index - 1], scenes[scene.index - 2]
    local last = -math.huge
    for _, x in ipairs(a.memory.marks or {}) do
        last = (x.kind == "hit" or x.kind == "rescue") and x.time or last
    end
    local seen = {
        -- Hits in this scene count together with those of the last one.
        before = between(a, before and before.time or scene.time, t + 1),
        earlier = earlier and between(a, earlier.time, before.time) or 0,
        source = between(a, -math.huge, t + 1, scene.machine)
            + (coach.past and coach.past[scene.machine] or 0),
        rate = 60 * between(a, a.from, t + 1) / max(15, t - a.from),
        since = min(30, t - max(a.from, last)),
        grazes = (a.score.grazes or 0) / max(5, t - a.from),
        still = coach.spot and min(15, t - coach.spot.time) or 0,
        edge = a.director.style == "edge",
        ratio = coach.ratios[scene.machine] or 1,
        clean = 0,
    }
    for i = between(a, scene.time, t + 1) == 0 and scene.index - 1 or 0, 1, -1 do
        if scenes[i].time < a.from - 0.1 or between(a, scenes[i].time, scenes[i].stop) > 0 then
            break
        end
        seen.clean = seen.clean + 1
    end
    return seen
end

--- The numbers of a scene as the song wrote it.
local function written(scene)
    local gap, speed, level, n = 0, 0, 0, max(1, #scene.shapes)
    for _, q in ipairs(scene.shapes) do
        gap, speed, level = gap + q.gap, speed + q.speed, level + q.level
    end
    return { gap / n, speed / n, level / n, 60 * scene.aims / (scene.stop - scene.time) }
end

function C.vector(a, scene, seen)
    local x = written(scene)
    for _, v in ipairs({
        scene.star,
        scene.heat,
        scene.style.name == "chorus" and 1 or 0,
        modes[a.chart.mode or "normal"],
        scene.stop - (C.turn(scene) or scene.time),
        scene.visit,
        seen.before,
        seen.earlier,
        seen.source,
        seen.rate,
        a.hp,
        seen.since,
        seen.grazes,
        seen.still,
        seen.edge and 1 or 0,
    }) do
        x[#x + 1] = v
    end
    for _, name in ipairs(machines) do
        x[#x + 1] = scene.machine == name and 1 or 0
    end
    return x
end

--- The chance of a hit for every choice. The tree judges the situation. What a
-- choice changes was measured apart, by drawing choices by lot. Earlier runs
-- shift it: who has always struggled with a pattern will struggle again.
function C.chances(a, scene, seen)
    local model, list = a.coach.model, {}
    local p = max(0.01, min(0.99, Risk.predict(model, C.vector(a, scene, seen))))
    for _, choice in ipairs(C.choices) do
        local odds = p / (1 - p) * seen.ratio * (model.effects[choice] or 1)
        list[choice] = odds / (1 + odds)
    end
    return list
end

-- Which choices are fair right now. Hell never gets easier, nobody is punished
-- after a hit, and calm needs a reason that can be said.
local function allowed(a, scene, seen)
    local coach, mode = a.coach, a.chart.mode or "normal"
    local list = { plain = true }
    -- With half of the lives gone nobody is pushed any further.
    local strong = a.hp > balance.lives / 2
    if not coach.fixed then
        list.calm = mode ~= "hell" and (seen.before + seen.source > 0 or seen.ratio >= 1.25)
        list.grow = strong and seen.clean >= (mode == "easy" and 2 or 1)
    end
    -- The same answer never comes three times in a row.
    local one, two
    for i = scene.index - 1, 1, -1 do
        if not a.chart.plan.scenes[i].special then
            if not one then
                one = coach.picks[i] and coach.picks[i].choice or "plain"
            else
                two = coach.picks[i] and coach.picks[i].choice or "plain"
                break
            end
        end
    end
    if one == two and one ~= "plain" and one then
        list[one] = nil
    end
    list.hunt = seen.still >= balance.coach.wait
        and seen.before == 0
        and strong
        and #scene.spares > 0
        and one ~= "hunt"
        and two ~= "hunt"
    return list
end

local titles = { calm = "CALMER", grow = "GROWS", hunt = "FOUND YOU" }
local function times(n)
    return n == 1 and "once" or n == 2 and "twice" or n .. " times"
end

--- Why, in words the player can check.
local function reason(choice, scene, seen)
    local name = Report.names[scene.machine]
    if choice == "calm" then
        return seen.source > 0 and name .. " hit you " .. times(seen.source)
            or seen.before > 0 and "you were hit " .. times(seen.before) .. " just now"
            or name .. " was hard for you before"
    elseif choice == "grow" then
        return seen.clean == 1 and "a clean scene" or seen.clean .. " clean scenes"
    elseif choice == "hunt" then
        return "you stayed in one place"
    end
end

--- The answer that was given a moment ago, if there is one.
function C.latest(a)
    for _, pick in pairs(a.coach and a.coach.picks or {}) do
        if pick.choice ~= "plain" and a.time >= pick.time and a.time - pick.time < 0.5 then
            return pick
        end
    end
end

--- A title and the reason for the player, or nothing when the scene is as written.
function C.text(pick)
    if pick.reason then
        return titles[pick.choice], pick.reason
    end
end

--- Decide once for a scene. The answer stays until the scene is over.
function C.pick(a, scene)
    local coach = a.coach
    local pick = coach.picks[scene.index]
    if pick then
        return pick
    end
    local seen = C.look(a, scene)
    pick = { choice = "plain", seen = seen, index = scene.index, time = a.time }
    coach.picks[scene.index] = pick
    if not C.turn(scene) then
        return pick
    end
    if coach.force then
        pick.choice = type(coach.force) == "function" and coach.force(a, scene, seen) or coach.force
        pick.x = C.vector(a, scene, seen)
        return pick
    end
    local list = allowed(a, scene, seen)
    if coach.model then
        -- Fewer lives, less pressure.
        pick.chances = C.chances(a, scene, seen)
        pick.target = balance.coach.target[a.chart.mode or "normal"] * (0.4 + 0.6 * a.hp / balance.lives)
    end
    local off = pick.target and pick.chances.plain - pick.target or 0
    if list.hunt then
        pick.choice = "hunt"
    elseif coach.model then
        -- Near the aim the song stays as it was written.
        pick.choice = off > balance.coach.margin and list.calm and "calm"
            or off < -balance.coach.margin and list.grow and "grow"
            or "plain"
    elseif list.calm and (seen.before >= 2 or seen.source >= 2 or seen.ratio >= 1.6) then
        pick.choice = "calm"
    elseif list.grow and seen.clean >= 2 then
        pick.choice = "grow"
    end
    pick.reason = reason(pick.choice, scene, seen)
    return pick
end

--- The shot as the AI wants it, or nothing. The plan keeps its own.
function C.apply(a, q)
    local turn = C.turn(q.scene)
    if not turn or q.time < turn - 0.06 or q.shot ~= "shape" and q.shot ~= "aim" then
        return q
    end
    local k = balance.coach[C.pick(a, q.scene).choice]
    if q.shot == "aim" then
        -- A calm scene aims every other time.
        return (q.step - 1) % (k.aims or 1) == 0 and q or nil
    end
    if k.mute and q.thin then
        -- A calm scene answers only the drums, soft steps stay silent.
        return nil
    end
    if k.gap == 1 and k.speed == 1 and k.level == 0 and k.most >= q.level then
        return q
    end
    local new = {}
    for key, v in pairs(q) do
        new[key] = v
    end
    new.speed = q.speed * k.speed
    new.gap, new.level = q.gap * k.gap, min(k.most, q.level + k.level)
    new.thin = q.thin and new.level < 4
    new.turned = q.turned and new.level > 1
    return new
end

--- The hunter closes the place where the player waits. The trap is written with
-- the scene and falls on its snare. After the first one it only comes back for
-- somebody who waits again, so moving on is the answer.
function C.extra(a, scene, fire)
    local pick = scene and a.coach.picks[scene.index]
    local rule = pick and balance.coach[pick.choice]
    if not rule or not rule.traps then
        return
    end
    pick.next, pick.traps = pick.next or 1, pick.traps or 0
    while scene.spares[pick.next] and scene.spares[pick.next].warningTime <= a.time do
        local q, spot = scene.spares[pick.next], a.coach.spot
        pick.next = pick.next + 1
        if
            q.warningTime >= pick.time - 0.02
            and pick.traps < rule.traps
            and q.time - (pick.trap or -9) >= rule.every
            and (pick.traps == 0 or spot and a.time - spot.time >= rule.again)
        then
            pick.traps, pick.trap = pick.traps + 1, q.time
            fire(a, q)
        end
    end
end

--- How often the player was hit after a decision, until its scene was over.
function C.outcome(a, pick)
    local s = a.chart.plan.scenes[pick.index]
    return between(a, pick.time, s.stop)
end

--- The decisions worth telling after a run, two at most, in the order they came.
function C.story(a)
    local list, plan = {}, a.chart.plan
    for i, pick in pairs(a.coach and a.coach.picks or {}) do
        local s = plan.scenes[i]
        if pick.reason and a.time > pick.time + 3 then
            local hits, name = C.outcome(a, pick), Report.names[s.machine]
            local what = pick.choice == "calm" and "Calmer " .. name:gsub("^the ", "")
                or pick.choice == "grow" and "Fuller " .. name:gsub("^the ", "")
                or "Hunted in " .. name
            -- A choice that worked is the better story, and changes are rarer than growth.
            local value = (pick.choice == "grow" and 0 or 2) + (hits == 0 and 1 or 0) + i / 100
            list[#list + 1] = {
                index = i,
                value = value,
                text = what .. ": " .. (hits == 0 and "no hit" or "hit " .. times(hits)),
            }
        end
    end
    table.sort(list, function(x, y)
        return x.value > y.value
    end)
    local best = { list[1], list[2] }
    table.sort(best, function(x, y)
        return x.index < y.index
    end)
    return best
end

--- A model is the tree and the effect of every choice.
function C.decode(bytes)
    local m = Risk.decode(bytes, C.version, #C.inputs)
    for _, choice in ipairs(C.choices) do
        local x = m and type(m.effects) == "table" and m.effects[choice]
        if type(x) ~= "number" or x < 0.2 or x > 5 then
            return nil
        end
    end
    return m
end

function C.load()
    local function read(path)
        return C.decode(love.filesystem.read(path))
    end
    return read(C.file) or read("assets/" .. C.file)
end

return C
