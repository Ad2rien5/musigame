local Mind = require("music_run.mind")
local Report = require("music_run.report")
-- What the AI remembers about the player between runs. For every machine it
-- keeps the hits it expected and the hits that happened. Few runs stay close to
-- the average player, many runs move the estimate toward this one. It stores no
-- audio, path or song name.
local H = { version = 1, file = "player18.json" }
-- Average hits per minute of simulated players on 32 songs, by machine and star.
local usual = {
    turntable = 1.4,
    drumkit = 0.8,
    equalizer = 0.65,
    strings = 0.3,
    lasers = 1.2,
    cover = 2.4,
    spot = 1.9,
    rush = 1.2,
    own = 1.1,
    enemies = 0.15,
}
-- Hits of the same players on the other modes, compared with Normal.
local strain = { easy = 0.7, normal = 1, hell = 1.5 }
local star = { 0.3, 0.65, 1, 1.1, 2.2 }
-- The prior weighs as much as this many expected hits.
local prior, memory = 2.5, 0.93
local log, abs = math.log, math.abs
local living = { ["the trap"] = true }

function H.source(name)
    return living[name] and "enemies" or name
end

function H.new()
    return {
        version = H.version,
        runs = 0,
        machines = {},
        moving = { left = 0, right = 0, still = 0 },
        hits = { left = 0, right = 0, still = 0 },
        fled = { left = 0, right = 0, up = 0, down = 0 },
    }
end

--- Broken or old files start over instead of breaking a run.
function H.check(x)
    if
        type(x) ~= "table"
        or x.version ~= H.version
        or type(x.runs) ~= "number"
        or type(x.machines) ~= "table"
    then
        return H.new()
    end
    for name, m in pairs(x.machines) do
        if
            not usual[name]
            or type(m) ~= "table"
            or type(m.hits) ~= "number"
            or type(m.expected) ~= "number"
        then
            return H.new()
        end
    end
    for _, key in ipairs({ "moving", "hits" }) do
        for _, side in ipairs({ "left", "right", "still" }) do
            if type(x[key]) ~= "table" or type(x[key][side]) ~= "number" then
                return H.new()
            end
        end
    end
    -- Files from before the mind game know no ways to flee. The rest of them stays.
    for _, move in ipairs(Mind.moves) do
        if type(x.fled) ~= "table" or type(x.fled[move]) ~= "number" or x.fled[move] < 0 then
            x.fled = H.new().fled
        end
    end
    return x
end

--- The share of every way to flee, for the first guesses of a run.
function H.moves(p)
    local list, sum = {}, 0
    for _, move in ipairs(Mind.moves) do
        sum = sum + p.fled[move] + 2
    end
    for _, move in ipairs(Mind.moves) do
        list[move] = (p.fled[move] + 2) / sum
    end
    return list
end

--- Learn from one finished stretch of play.
function H.observe(p, a)
    local plan = a.chart.plan
    if not plan or not plan.scenes or a.time - a.from < 8 then
        return p
    end
    local scale = star[plan.profile.difficulty] * strain[a.chart.mode or "normal"]
    p.runs = p.runs + 1
    for _, m in pairs(p.machines) do
        m.hits, m.expected = memory * m.hits, memory * m.expected
    end
    local function add(name, hits, expected)
        if usual[name] then
            local m = p.machines[name] or { hits = 0, expected = 0 }
            p.machines[name] = m
            m.hits, m.expected = m.hits + hits, m.expected + expected
        end
    end
    for _, s in ipairs(plan.scenes) do
        local long = math.max(0, math.min(a.time, s.stop) - math.max(a.from, s.time)) / 60
        local name = s.special or s.machine
        if long > 0 and usual[name] then
            add(name, 0, long * scale * usual[name])
        end
    end
    for _, x in ipairs(a.memory.marks or {}) do
        if x.time >= a.from and (x.kind == "hit" or x.kind == "rescue") then
            add(H.source(x.source), 1, 0)
            if x.side then
                p.hits[x.side] = p.hits[x.side] + 1
            end
        end
    end
    for side, t in pairs(a.moves or {}) do
        p.moving[side] = p.moving[side] + t / 60
    end
    local mind = a.coach and a.coach.mind
    for _, move in ipairs(mind and Mind.moves or {}) do
        -- A retry goes on with the same mind, so every move is told once.
        p.fled[move], mind.new[move] = memory * p.fled[move] + mind.new[move], 0
    end
    return p
end

--- How much harder each machine is for this player than for the average one.
function H.ratios(p)
    local list = {}
    for name, m in pairs(p.machines) do
        list[name] = math.max(0.4, math.min(2.5, (m.hits + prior) / (m.expected + prior)))
    end
    return list
end

--- The largest change between two sets of ratios, as a factor of e.
function H.drift(old, new)
    local most = 0
    for name in pairs(usual) do
        most = math.max(most, abs(log((new[name] or 1) / (old[name] or 1))))
    end
    return most
end

--- The machine that troubles this player clearly more than the others.
function H.weakest(ratios, cast)
    local worst
    for _, name in ipairs(cast) do
        if (ratios[name] or 1) >= 1.25 and (not worst or ratios[name] > ratios[worst]) then
            worst = name
        end
    end
    return worst
end

function H.reason(p, cast)
    local worst = H.weakest(H.ratios(p), cast)
    local text = worst
            and Report.names[worst]:gsub("^%l", string.upper) .. " catches you most, so it comes early and calm"
        or nil
    local left = (p.hits.left + 1) / (p.moving.left + 1)
    local right = (p.hits.right + 1) / (p.moving.right + 1)
    if p.hits.left + p.hits.right >= 8 and math.max(left, right) > 1.6 * math.min(left, right) then
        local side = left > right and "left" or "right"
        text = "You get hit more while moving " .. side .. (text and ". " .. text or "")
    end
    return text
end

--- Settings can switch the memory off without losing it.
function H.load()
    local ok, x = pcall(function()
        return require("vendor.json").decode(love.filesystem.read(H.file))
    end)
    return H.check(ok and x or nil)
end

function H.save(p)
    return love.filesystem.write(H.file, require("vendor.json").encode(p))
end
return H
