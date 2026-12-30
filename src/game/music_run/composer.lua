local balance = require("music_run.balance")
local Fair = require("music_run.fair")
local Show = require("music_run.show")
local Themes = require("music_run.themes")
local Voices = require("music_run.voices")
local pilot = require("music_run.pilot")
local sim = require("music_run.runtime")
-- The AI that writes the attacks of a song. It is an evolutionary search: it reads
-- the mix, invents attacks, lets simulated players try every one of them on the
-- song itself, keeps the best, crosses and changes them, and starts over. Its dice
-- start from the audio, so the same recording always gets the same attacks.
-- `crew` is how many simulated players fit the finished song to its modes.
local C = { crowd = 14, elite = 4, rounds = 4, crew = 2 }
local ceil, floor, max, min, abs, exp = math.ceil, math.floor, math.max, math.min, math.abs, math.exp
local sqrt, sin = math.sqrt, math.sin

-- ---------------------------------------------------------------- Dice

local function dice(seed)
    local x = 7
    for ch in seed:gmatch(".") do
        x = (x * 131 + ch:byte()) % 2147483647
    end
    local d = {}
    function d.roll()
        x = (x * 16807) % 2147483647
        return x / 2147483647
    end
    --- One entry of a list, by weight.
    function d.pick(list, weights)
        local sum = 0
        for _, k in ipairs(list) do
            sum = sum + (weights and weights[k] or 1)
        end
        local u = d.roll() * sum
        for _, k in ipairs(list) do
            u = u - (weights and weights[k] or 1)
            if u <= 0 then
                return k
            end
        end
        return list[#list]
    end
    return d
end

-- ---------------------------------------------------------------- Listening

-- Centre and spread of every layer over 32 varied recordings.
local usual = {
    drums = { 0.166, 0.053 },
    bass = { 0.25, 0.069 },
    vocals = { 0.233, 0.088 },
    other = { 0.308, 0.089 },
    hat = { 0.043, 0.015 },
    sway = { 0.35, 0.15 },
}
-- The same for quick estimates, which hear the layers less apart.
local rough = {
    drums = { 0.197, 0.025 },
    bass = { 0.182, 0.036 },
    vocals = { 0.197, 0.026 },
    other = { 0.245, 0.02 },
    hat = { 0.18, 0.026 },
    sway = { 0.095, 0.074 },
}
local layers = { "drums", "bass", "vocals", "other", "hat" }

--- What stands out in these scenes, and which parts of an attack suit that.
function C.listen(c, scenes)
    local z, sum, norm = {}, 1e-6, c.basic and rough or usual
    local steps, turns = 0, 0
    for _, k in ipairs(layers) do
        z[k] = 0
    end
    for _, s in ipairs(scenes) do
        for t = s.time, s.stop, 0.2 do
            for _, k in ipairs(layers) do
                local x = sim.value(c, k, t)
                z[k], sum = z[k] + x, sum + x
            end
            steps = steps + 1
            turns = turns + abs(sim.value(c, "tune", t + 0.2) - sim.value(c, "tune", t))
        end
    end
    local best
    for _, k in ipairs(layers) do
        z[k] = max(-1.5, min(2, (z[k] / sum - norm[k][1]) / norm[k][2]))
        best = (not best or z[k] > z[best]) and k or best
    end
    -- How far the tune wanders per second.
    local sway = max(-1.5, min(1.5, (turns / max(1, steps) / 0.2 - norm.sway[1]) / norm.sway[2]))
    local function w(x)
        return exp(0.8 * x)
    end
    return {
        loudest = best,
        layers = z,
        sway = sway,
        from = {
            top = w(z.bass),
            bottom = w(0.6 * z.bass + 0.4 * z.drums),
            left = w(z.other),
            right = w(0.6 * z.other + 0.4 * z.bass),
            sides = w(z.drums),
            ends = w(0.6 * z.drums + 0.4 * z.hat),
            center = w(z.vocals),
            corners = w(z.hat),
            rover = w(0.5 * z.vocals + 0.5 * sway),
        },
        front = {
            flat = w(-0.3),
            arrow = w(z.drums),
            melody = w(sway),
            steps = w(z.hat - 0.5 * sway),
        },
        ways = { comb = w(0.5 * sway), door = w(z.vocals), doors = w(z.drums) },
        flight = {
            straight = w(-0.6),
            turn = w(0.7 * z.drums),
            ["return"] = w(z.other),
            hover = w(0.6 * z.drums + 0.4 * z.hat),
            snake = w(0.6 * z.vocals + 0.4 * sway),
            swirl = w(0.5 * z.other + 0.5 * sway),
        },
        lead = {
            drums = w(1.5 * z.drums),
            bass = w(1.5 * z.bass),
            vocals = w(1.5 * z.vocals),
            other = w(1.5 * z.other),
        },
        strike = {
            equalizer = w(z.bass),
            strings = w(z.other),
            turntable = w(z.vocals),
            drumkit = w(z.drums),
        },
    }
end

-- ---------------------------------------------------------------- Inventing

local leads = { "drums", "bass", "vocals", "other" }
local genes = {
    from = function(d, m)
        return d.pick(Themes.from, m.from)
    end,
    front = function(d, m)
        return d.pick(Themes.front, m.front)
    end,
    ways = function(d, m)
        return d.pick(Themes.ways, m.ways)
    end,
    flight = function(d, m)
        return d.pick(Themes.flight, m.flight)
    end,
    first = function(d)
        return d.pick(Themes.grow)
    end,
    second = function(d)
        return d.pick(Themes.grow)
    end,
    strike = function(d, m)
        return d.pick(Themes.strikes, m.strike)
    end,
    lead = function(d, m)
        return d.pick(leads, m.lead)
    end,
    bend = function(d)
        return 100 + 20 * floor(8 * d.roll())
    end,
    tilt = function(d)
        return d.pick({ -0.3, -0.18, 0, 0, 0.18, 0.3 })
    end,
    waves = function(d)
        return 1 + floor(4 * d.roll())
    end,
    every = function(d)
        return 1 + floor(3 * d.roll())
    end,
}
local order = {
    "from",
    "front",
    "ways",
    "flight",
    "first",
    "second",
    "strike",
    "lead",
    "bend",
    "tilt",
    "waves",
    "every",
}

--- Parts that cannot go together are put right, so no try is wasted. With `doors` the
-- theme has to be a wall whose way out moves with the melody.
local function tidy(x, doors)
    if doors then
        x.from = x.from == "rover" and "center" or x.from
        x.ways = x.ways == "comb" and "door" or x.ways
    end
    if x.from == "rover" then
        x.ways = "comb"
    end
    if x.first == x.second then
        x.second = x.first == "mirror" and "sway" or "mirror"
    end
    if x.ways ~= "comb" then
        -- Walls need time to pass their doors, and doors keep still while they lean.
        x.every, x.tilt = max(2, x.every), 0
    end
    if x.flight == "snake" or x.flight == "swirl" then
        -- Lines that wind stay lines only if they start as one.
        x.front = "flat"
    end
    if x.flight ~= "straight" then
        -- Everybody has to be in the room before the bend.
        x.tilt, x.bend = 0, min(x.bend, 140)
    end
    if x.front == "flat" then
        x.bend, x.waves = 0, 1
    else
        -- A front that hardly bends looks like a flat one.
        x.bend = max(100, x.bend)
        -- Every fold of the front needs room, a melody twice as much as an arrow.
        local long = x.from == "top" or x.from == "bottom" or x.from == "ends"
        x.waves = min(x.waves, (long and 4 or 2) / (x.front == "melody" and 2 or 1))
    end
    return x
end

local function invent(d, music, doors)
    local x = {}
    for _, k in ipairs(order) do
        x[k] = genes[k](d, music)
    end
    return tidy(x, doors)
end

local function child(d, music, a, b, doors)
    local x = {}
    for _, k in ipairs(order) do
        x[k] = (d.roll() < 0.5 and a or b)[k]
    end
    for _ = 1, 1 + floor(2 * d.roll()) do
        local k = d.pick(order)
        x[k] = genes[k](d, music)
    end
    return tidy(x, doors)
end

local function key(x)
    local s = ""
    for _, k in ipairs(order) do
        s = s .. (type(x[k]) == "number" and string.format("%.2f", x[k]) or x[k]) .. "/"
    end
    return s
end

-- ---------------------------------------------------------------- Looks

local wide, high, turns = 6, 4, 8
--- What an attack looks like, whatever the tempo: which way the shots fly in every
-- part of the room, for a tune that rises and falls once.
local function look(send)
    local f = {}
    for i = 1, wide * high * turns do
        f[i] = 0
    end
    for step = 1, 12 do
        local tune = 0.5 + 0.5 * sin(step * 0.52)
        local e = { shots = {}, origin = 0 }
        send(e, step, tune)
        for _, b in ipairs(e.shots) do
            local u = (math.atan2 or math.atan)(b.dy, b.dx) / (2 * math.pi) * turns % turns
            local k, part = floor(u), u % 1
            for age = 0.5, 6, 0.5 do
                local x, y = b.x + b.dx * b.speed * age, b.y + b.dy * b.speed * age
                if
                    (not b.out or age < b.out)
                    and age >= (b.from or 0)
                    and x > 64
                    and x < 1216
                    and y > 72
                    and y < 648
                then
                    local cell = floor((y - 72) / 144) * wide + floor((x - 64) / 192)
                    local at = cell * turns + 1
                    f[at + k % turns] = f[at + k % turns] + 1 - part
                    f[at + (k + 1) % turns] = f[at + (k + 1) % turns] + part
                end
            end
        end
    end
    local sum = 0
    for i = 1, #f do
        sum = sum + f[i] * f[i]
    end
    for i = 1, #f do
        f[i] = f[i] / sqrt(max(1e-9, sum))
    end
    return f
end

--- How a theme looks. The front and the ways count as well as the flight.
function C.look(theme, mark)
    return {
        flow = look(function(e, step, tune)
            local q = {
                theme = theme,
                step = step,
                level = step > 6 and 2 or 1,
                gap = 126,
                speed = 150,
                door = tune,
            }
            Themes.wave(e, q, mark, 300 * tune, tune, Voices.add)
        end),
        front = theme.front,
        ways = theme.ways,
        from = theme.from,
        flight = theme.flight,
    }
end

--- How easy it is to read, from 0 to 1: the share of all shots whose two nearest
-- neighbours belong to the same wave. Otherwise lines dissolve into scattered dots.
function C.clear(theme, mark)
    local good, all = 0, 0
    local pace = max(Themes.pace(theme), 65 * theme.every)
    for _, now in ipairs({ 5, 9, 14 }) do
        local list = {}
        for step = now - 8, now do
            local tune, e = 0.5 + 0.5 * sin(step * 0.4), { shots = {}, origin = 0 }
            local level = step > 10 and 3 or step > 5 and 2 or 1
            local q =
                { theme = theme, step = max(1, step), level = level, gap = 140, speed = 100, door = tune }
            Themes.wave(e, q, mark, 200 * tune, tune, Voices.add)
            local far = pace * (now - step + 0.5)
            for _, b in ipairs(e.shots) do
                local x, y = b.x + b.dx * far, b.y + b.dy * far
                local here = far / 100 >= (b.from or 0) and (not b.out or far / 100 < b.out)
                if here and x > 64 and x < 1216 and y > 72 and y < 648 then
                    list[#list + 1] = { x, y, step }
                end
            end
        end
        for i, p in ipairs(list) do
            local one, two, a, b = math.huge, math.huge, nil, nil
            for k, o in ipairs(list) do
                local d = i ~= k and (p[1] - o[1]) ^ 2 + (p[2] - o[2]) ^ 2 or math.huge
                if d < one then
                    one, two, a, b = d, one, o, a
                elseif d < two then
                    two, b = d, o
                end
            end
            all = all + 1
            good = good + (a and b and a[3] == p[3] and b[3] == p[3] and 1 or 0)
        end
    end
    return good / max(1, all)
end

--- The closest distance between two waves at which a theme stays easy to read. So as
-- many notes as possible send one.
function C.close(theme, mark)
    theme.pace = nil
    local most = Themes.pace(theme)
    for pace = floor(0.68 * most), most, 10 do
        theme.pace = pace
        if C.clear(theme, mark) >= 0.7 then
            return pace
        end
    end
    theme.pace = most
    return most
end

--- The same for one of the known machines.
function C.known(name)
    return {
        flow = look(function(e, step, tune)
            local q = { step = step, level = step > 6 and 2 or 1, gap = 126, speed = 150 }
            q.scene = { index = 1, visit = 1 }
            Show.waves[name](e, q, 300 * tune)
        end),
        front = "flat",
        ways = "comb",
        flight = "straight",
    }
end

--- From 0, the same, to 1, nothing in common.
function C.apart(a, b)
    local same = 0
    for i, x in ipairs(a.flow) do
        same = same + x * b.flow[i]
    end
    local function other(k)
        return a[k] ~= b[k] and 0.15 or 0
    end
    return 0.55 * (1 - same) + other("front") + other("ways") + other("flight")
end

-- ---------------------------------------------------------------- Trying

--- A chart that holds one scene only, played by the machine under test.
-- With `short` it is only played as long as it takes to show all its parts.
local function rehearse(c, scene, themes, change, short)
    local plan, own = {}, {}
    for k, v in pairs(c.plan) do
        plan[k] = v
    end
    for k, v in pairs(scene) do
        own[k] = v
    end
    for k, v in pairs(change) do
        own[k] = v
    end
    plan.scenes, plan.themes = {}, themes
    for i, s in ipairs(c.plan.scenes) do
        plan.scenes[i] = s == scene and own or s
    end
    if short and scene.stop - scene.time > 14 then
        own.bars = {}
        for i, bar in ipairs(scene.bars) do
            own.bars[i] = bar.stop - scene.time <= 14 and bar or nil
        end
        own.stop = #own.bars > 2 and own.bars[#own.bars].stop or scene.stop
        own.bars = #own.bars > 2 and own.bars or scene.bars
        own.clear = own.stop - 0.2
    end
    plan.start, plan.finish = max(0, scene.time - 1), min(c.plan.finish, own.stop)
    plan.events = Show.compose(c, plan, sim.value, { own })
    local chart = setmetatable({ plan = plan, selectedStart = plan.start }, { __index = c })
    return chart
end

local players = {
    { delay = 0.25, x = 560, y = 520 },
    { delay = 0.42, x = 720, y = 420 },
    { delay = 0.33, x = 640, y = 560 },
    { delay = 0.17, x = 500, y = 440 },
}

-- People who play for the first time, for the modes made for them.
local newcomers = {
    { delay = 0.42, x = 640, y = 460, clumsy = true },
    { delay = 0.38, x = 520, y = 400, clumsy = true },
    { delay = 0.45, x = 760, y = 520, clumsy = true },
    { delay = 0.4, x = 640, y = 560, clumsy = true },
}

--- Play it. Returns what simulated players and the search for ways found. The search
-- is quick, so the players only come if `worth` it.
local function try(c, scenes, themes, change, worth)
    local out, charts = { hits = 0, seconds = 0, lost = 0, idle = 0 }, {}
    for i, scene in ipairs(scenes) do
        change.visit = i
        local chart = rehearse(c, scene, themes, change, true)
        charts[i] = chart
        local a = sim.new(chart, chart.plan.start, c.duration)
        a.player.y = 560
        local _, lost, _, stay = Fair.measure(a, sim, require("music_run.attacks").make)
        local still = 0
        for cell = 0, Fair.cells - 1 do
            still = still + (stay[cell] and 0 or 1)
        end
        out.lost = out.lost + #lost
        out.idle = max(out.idle, still / Fair.cells)
    end
    if worth and (out.lost > 0 or not worth(out)) then
        return out
    end
    for i, chart in ipairs(charts) do
        for k = 1, 2 do
            local p = players[k]
            local _, game = pilot(chart, "human", {
                delay = p.delay,
                x = p.x,
                y = p.y,
                homeX = p.x,
                homeY = p.y,
                endless = true,
            })
            for _, m in ipairs(game.memory.marks or {}) do
                out.hits = out.hits + ((m.kind == "hit" or m.kind == "rescue") and 1 or 0)
            end
            out.seconds = out.seconds + chart.plan.finish - scenes[i].time
        end
    end
    out.rate = 60 * out.hits / max(1, out.seconds)
    return out
end

--- Up to `n` scenes for a rehearsal, spread over the song.
local function choose(plan, loud, n)
    local list, out = {}, {}
    for _, s in ipairs(plan.scenes) do
        if not s.special and (s.style.name == "chorus") == loud and #s.bars > 2 then
            list[#list + 1] = s
        end
    end
    for i = 1, min(n, #list) do
        out[i] = list[1 + floor((i - 1) * (#list - 1) / max(1, min(n, #list) - 1))]
    end
    return out
end

-- ---------------------------------------------------------------- The search

local function fit(music, x)
    local sum = 0
    for _, k in ipairs({ "from", "front", "ways", "lead", "flight" }) do
        local top = 0
        for _, w in pairs(music[k]) do
            top = max(top, w)
        end
        sum = sum + music[k][x[k]] / top / 5
    end
    return sum
end

local function search(c, d, scenes, others, goal, far, rules, tell)
    local music, mark = C.listen(c, scenes), c.plan.signature
    local crowd, seen, tried, keep = {}, {}, 0, 2 * C.elite
    local function better(a, b)
        return a.score > b.score or a.score == b.score and key(a.theme) < key(b.theme)
    end
    local function judge(x)
        local id = key(x)
        if seen[id] then
            return
        end
        seen[id] = true
        tried = tried + 1
        -- The themes of one song never come from the same place or fly the same way.
        local own, near, new, clear =
            C.look(x, mark), 1, 1, not rules.avoid[x.from] and not rules.flown[x.flight]
        local taken, same = 0, 0
        for _, o in ipairs(others) do
            -- Main themes keep their full distance, all others at least half of it.
            local away = C.apart(own, o.look)
            near, clear = min(near, away), clear and away >= (o.close and 0.5 or 1) * far
            -- Songs share out the places, so two in a row do not start alike.
            taken = taken + (not o.close and o.look.from == x.from and 1 or 0)
            same = same + (o.close and 0 or 1)
        end
        for _, o in ipairs(C.guests()) do
            new = min(new, C.apart(own, o))
        end
        local h = { theme = x, look = own, near = near, new = new, fit = fit(music, x) }
        h.clear = C.clear(x, mark)
        clear = clear and h.clear > 0.6
        taken = taken / (1 + same / #Themes.from)
        -- What it can reach at best. Without a chance to be kept it is not played.
        local best = 1.2 * h.fit + 1.2 * near + 1.5 * new + 2 * h.clear - 0.7 * taken
        local function worth(r)
            local score = best - 4 * max(0, r.idle - 0.06)
            return (#crowd < keep or score > crowd[keep].score) and score
        end
        if clear and worth({ idle = 0 }) then
            h.run = try(
                c,
                scenes,
                { main = x, chorus = x, bridge = x },
                { machine = "own", theme = "main" },
                worth
            )
            if h.run.rate then
                h.score = worth(h.run) - 0.12 * abs(h.run.rate - goal)
                crowd[#crowd + 1] = h
                table.sort(crowd, better)
            end
        end
        if tell then
            tell(h, tried, C.sounds[music.loudest])
        end
    end
    for _ = 1, 2 * C.crowd do
        judge(invent(d, music, rules.doors))
    end
    for _ = 1, rules.rounds or C.rounds do
        local top = min(C.elite, #crowd)
        for _ = 1, C.crowd do
            if top < 2 then
                judge(invent(d, music, rules.doors))
            else
                local a, b = crowd[1 + floor(top * d.roll())], crowd[1 + floor(top * d.roll())]
                judge(child(d, music, a.theme, b.theme, rules.doors))
            end
        end
    end
    return crowd, music, tried
end

C.sounds = {
    drums = "strong drums",
    bass = "a heavy bass",
    vocals = "a leading voice",
    other = "a rich melody",
    hat = "busy cymbals",
}

--- Design all three themes. `fresh(mode)` returns the song compiled for a mode, without
-- themes, and `others` holds the looks that are taken already and the role of each: a theme
-- keeps its full distance to all others of its own role.
function C.design(fresh, seed, others, tell)
    local c, d = fresh("normal"), dice(seed)
    local plan = c.plan
    local verse, loud = choose(plan, false, 2), choose(plan, true, 2)
    verse = #verse > 0 and verse or loud
    loud = #loud > 0 and loud or verse
    if #verse == 0 then
        return nil
    end
    local limit = C.limit()
    local out, looks, total =
        { version = Themes.version, contour = plan.signature.contour, reason = {} }, {}, 0
    local avoid, flown = {}, {}
    for _, role in ipairs(Themes.roles) do
        local scenes, taken = role == "chorus" and loud or verse, {}
        for i, o in ipairs(others or {}) do
            taken[i] = { look = o.look, close = o.of ~= role }
        end
        for _, own in ipairs(Themes.roles) do
            taken[#taken + 1] = looks[own] and { look = looks[own] } or nil
        end
        -- A new attack should be about as hard as the known machines of this song.
        local goal = 0
        for i = 1, 2 do
            goal = goal + try(c, scenes, nil, { machine = plan.cast[i] }).rate / 2
        end
        -- One of the first two themes always has the way out that follows the melody.
        local rules = { doors = role == "chorus" and out.main.ways == "comb", avoid = avoid, flown = flown }
        -- The third theme only has to fill in, so it gets half of the search.
        rules.rounds = role == "bridge" and ceil(C.rounds / 2) or nil
        -- Among many songs a place of its own can be hard to find. Then the distance shrinks.
        local best, music, tried
        for _, near in ipairs({ 1, 0.75, 0.5, 0.3 }) do
            local list
            list, music, tried =
                search(c, d, scenes, taken, goal, near * limit, rules, tell and function(h, n, heard)
                    tell(h, total + n, heard)
                end)
            total = total + tried
            for _, h in ipairs(list) do
                if
                    not best
                    and C.proof(
                        fresh,
                        { main = out.main or h.theme, chorus = out.chorus or h.theme, bridge = h.theme },
                        role
                    )
                then
                    best = h
                end
            end
            if best then
                break
            end
        end
        if not best then
            return nil, "no fair " .. role .. " theme"
        end
        out[role], looks[role] = best.theme, best.look
        C.close(best.theme, plan.signature)
        avoid[best.theme.from], flown[best.theme.flight] = true, true
        out.reason[role] = C.sounds[music.loudest]
        out[role .. "Score"] =
            { score = best.score, goal = goal, rate = best.run.rate, near = best.near, clear = best.clear }
    end
    out.tried = total
    out.tune = C.balance(fresh, out, tell and function()
        tell(nil, total, "balance")
    end)
    return out, looks
end

local guests
--- The looks of the five known machines.
function C.guests()
    if not guests then
        guests = {}
        for i, name in ipairs({ "turntable", "drumkit", "equalizer", "strings", "lasers" }) do
            guests[i] = C.known(name)
        end
    end
    return guests
end

--- The looks of all themes in a list, for `C.design`. The list is sorted by audio.
function C.library(list, skip)
    local ids, out = {}, {}
    for id in pairs(list) do
        ids[#ids + 1] = id ~= skip and id or nil
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        for _, role in ipairs(Themes.roles) do
            out[#out + 1] = { look = C.look(list[id][role], { contour = list[id].contour }), of = role }
        end
    end
    return out
end

--- Two songs, and the two themes of one song, are at least as far apart as two of the
-- known machines often are.
function C.limit()
    local sum, n = 0, 0
    for i, a in ipairs(C.guests()) do
        for k = 1, i - 1 do
            sum, n = sum + C.apart(a, guests[k]), n + 1
        end
    end
    return 0.75 * sum / n
end

--- The whole song as it will be played, with a force from the balance.
local function whole(fresh, mode, out, force)
    local c, plan = fresh(mode), {}
    for k, v in pairs(c.plan) do
        plan[k] = v
    end
    plan.themes, plan.scenes = {}, {}
    for k, v in pairs(out) do
        plan.themes[k] = v
    end
    plan.themes.tune = { [mode] = force }
    for i, s in ipairs(c.plan.scenes) do
        plan.scenes[i] = {}
        for k, v in pairs(s) do
            plan.scenes[i][k] = v
        end
        plan.climax = s == c.plan.climax and plan.scenes[i] or plan.climax
        plan.last = s == c.plan.last and plan.scenes[i] or plan.last
    end
    Show.arrange(plan)
    plan.events = Show.compose(c, plan, sim.value)
    return setmetatable({ plan = plan, selectedStart = plan.start }, { __index = c })
end

--- Songs differ, but a mode should be as hard as its name on all of them. Simulated
-- players play the whole song, and the shots get faster and closer until they are hit as
-- often as the mode wants. The result is one number per mode.
function C.balance(fresh, out, tell)
    local rule, tune = balance.fit, {}
    local make = require("music_run.attacks").make
    for _, mode in ipairs({ "easy", "normal", "hell" }) do
        local want = rule.hits[mode] * (0.85 + 0.075 * (fresh(mode).plan.profile.difficulty - 1))
        local force, lo, hi = rule.first[mode], rule.least, rule.most
        local best, off
        for _ = 1, rule.tries do
            if tell then
                tell()
            end
            local chart = whole(fresh, mode, out, force)
            local n, seconds = 0, 0
            for k = 1, C.crew do
                local p = (mode == "hell" and players or newcomers)[k]
                local _, game = pilot(chart, "human", {
                    clumsy = p.clumsy,
                    delay = p.delay,
                    x = p.x,
                    y = p.y,
                    homeX = p.x,
                    homeY = p.y,
                    coach = require("music_run.coach").new(),
                    endless = true,
                })
                for _, m in ipairs(game.memory.marks or {}) do
                    n = n + ((m.kind == "hit" or m.kind == "rescue") and 1 or 0)
                end
                seconds = seconds + chart.plan.finish - chart.plan.start
            end
            local rate = 60 * n / seconds
            local far = abs(math.log((rate + 0.3) / (want + 0.3)))
            if not best or far < off then
                best, off = force, far
            end
            if rate < want then
                lo = force
            else
                hi = force
            end
            if far < 0.1 or hi - lo < 0.04 then
                break
            end
            force = max(lo + 0.02, min(hi - 0.02, force * ((want + 0.5) / (rate + 0.5)) ^ 0.4))
        end
        -- Hard is fine, closed is not.
        while best > rule.least do
            local chart = whole(fresh, mode, out, best)
            local a = sim.new(chart, chart.plan.start, chart.duration)
            a.player.y = 560
            local _, lost = Fair.measure(a, sim, make)
            if #lost == 0 then
                break
            end
            best = max(rule.least, best - 0.08)
        end
        tune[mode] = floor(100 * best + 0.5) / 100
    end
    return tune
end

--- Nobody may be trapped, in no mode and whatever the AI answers.
function C.proof(fresh, themes, role)
    local Coach, make = require("music_run.coach"), require("music_run.attacks").make
    for _, mode in ipairs({ "hell", "normal", "easy" }) do
        local c = fresh(mode)
        for _, scene in ipairs(choose(c.plan, role == "chorus", 3)) do
            for _, answer in ipairs({ "grow", "plain", "calm" }) do
                local chart = rehearse(c, scene, themes, { machine = "own", theme = role, visit = 2 })
                local a = sim.new(chart, chart.plan.start, c.duration)
                a.coach, a.player.y = Coach.new({ force = answer }), 560
                local _, lost = Fair.measure(a, sim, function(run, q, v)
                    q = Coach.apply(run, q)
                    return q and make(run, q, v) or {}
                end)
                if #lost > 0 then
                    return false
                end
            end
        end
    end
    return true
end

return C
