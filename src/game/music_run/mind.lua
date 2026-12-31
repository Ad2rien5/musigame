local balance = require("music_run.balance")
local Power = require("music_run.power")
local Steps = require("music_run.steps")
local Chamber = require("music_run.chamber")
-- The mind game. The machine learns which way this player flees. It reaches for the
-- place where they are and on into the way it expects them to take, and closes both
-- on the snare. So there is always a reason to leave and always a way that is bet
-- against. It shows its guess one bar ahead and never changes it, so it can be read
-- and fooled. No dice: the same moves always lead to the same guess.
local M = { moves = { "left", "right", "up", "down" } }
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local rule = balance.mind

local function clamp(x, a, b)
    return max(a, min(b, x))
end

--- How long the machine looks ahead: one bar, but never too short to react.
function M.lead(plan)
    return clamp(4 * (plan.beat or 0.45), rule.lead[1], rule.lead[2])
end

--- `prior` is the share of every move in earlier runs.
function M.new(prior)
    local m =
        { counts = {}, far = {}, path = {}, prior = {}, fled = {}, new = {}, right = 0, total = 0, row = 0 }
    for _, move in ipairs(M.moves) do
        m.prior[move] = prior and prior[move] or 0.25
        m.far[move], m.fled[move], m.new[move] = rule.far, 0, 0
    end
    return m
end

--- A checkpoint starts in another place. What was learned stays.
function M.rewind(m)
    m.path, m.pending, m.learned, m.row = {}, nil, nil, 0
end

--- Name the move from one place to another, and its length.
function M.move(x, y, u, v)
    local dx, dy = u - x, v - y
    local far = math.sqrt(dx * dx + dy * dy)
    if far < rule.still then
        return "still", far
    elseif abs(dx) >= abs(dy) then
        return dx < 0 and "left" or "right", far
    end
    return dy < 0 and "up" or "down", far
end

-- The place where the player was some time ago.
local function past(m, t)
    local list = m.path
    if not list[1] or list[1].time > t + 0.06 then
        return
    end
    for i = #list, 1, -1 do
        if list[i].time <= t + 0.001 then
            return list[i]
        end
    end
    return list[1]
end

-- What the next move may depend on, from the plainest to the finest: nothing, the
-- part of the room, the move before, and both.
local function contexts(m, p, lead)
    local zone = clamp(floor((p.x - 64) / 384), 0, 2) + 3 * clamp(floor((p.y - 72) / 192), 0, 2)
    local before = past(m, p.time - lead)
    local last = before and M.move(before.x, before.y, p.x, p.y) or "?"
    return { "all", "zone" .. zone, "after " .. last, zone .. last }
end

--- The chance of every move from here. Each finer context corrects the one before
-- as far as it has seen enough.
function M.chances(m, p, lead, w, h)
    w, h = w or 576, h or 288
    local list = {}
    for _, move in ipairs(M.moves) do
        list[move] = m.prior[move]
    end
    for _, key in ipairs(contexts(m, p, lead)) do
        local seen = m.counts[key]
        for _, move in ipairs(seen and M.moves or {}) do
            list[move] = (seen[move] + rule.trust * list[move]) / (seen.n + rule.trust)
        end
    end
    -- Nobody flees through a wall.
    local sum = 0
    list.left = p.x < 640 - w + rule.wall and 0 or list.left
    list.right = p.x > 640 + w - rule.wall and 0 or list.right
    list.up = p.y < 360 - h + rule.wall and 0 or list.up
    list.down = p.y > 360 + h - rule.wall and 0 or list.down
    for _, move in ipairs(M.moves) do
        sum = sum + list[move]
    end
    for _, move in ipairs(M.moves) do
        list[move] = list[move] / sum
    end
    return list
end

--- The likeliest move, how sure it is, and the place where it leads.
function M.read(m, p, lead, w, h)
    w, h = w or 576, h or 288
    local chances, best = M.chances(m, p, lead, w, h), nil
    for _, move in ipairs(M.moves) do
        best = (not best or chances[move] > chances[best] + 1e-9) and move or best
    end
    local far = clamp(m.far[best], rule.reach[1], rule.reach[2])
    local dx = best == "left" and -far or best == "right" and far or 0
    local dy = best == "up" and -far or best == "down" and far or 0
    return best, chances[best], clamp(p.x + dx, 686 - w, 594 + w), clamp(p.y + dy, 406 - h, 314 + h)
end

-- Remember a move, and forget old ones slowly. So a player who changes is noticed,
-- and a player who pretends is believed.
local function learn(m, p, move, far, lead)
    for _, key in ipairs(contexts(m, p, lead)) do
        local seen = m.counts[key]
        if not seen then
            seen = { n = 0 }
            for _, k in ipairs(M.moves) do
                seen[k] = 0
            end
            m.counts[key] = seen
        end
        for _, k in ipairs(M.moves) do
            seen[k] = rule.memory * seen[k]
        end
        seen[move] = seen[move] + 1
        seen.n = rule.memory * seen.n + 1
    end
    m.far[move] = m.far[move] + 0.2 * (far - m.far[move])
    m.fled[move], m.new[move] = m.fled[move] + 1, m.new[move] + 1
end

--- The strike for a guess, or nothing when it would close the last way out. Without
-- the AI it only closes the place where the player is.
function M.event(a, q, e, v)
    local m, p = a.coach and a.coach.mind, a.player
    local x, y, move, sure = p.x, p.y, nil, 0
    if m then
        local w, h = Chamber.at(a.chart.plan, q.time)
        move, sure, x, y = M.read(m, { x = p.x, y = p.y, time = a.time }, M.lead(a.chart.plan), w, h)
    end
    e.claw, e.stop, e.life = { p.x, p.y, x, y, rule.size }, q.time + rule.hold, rule.hold
    -- First the machine only looks there, then the claw appears.
    e.ring = q.time - rule.ring[a.chart.mode or "normal"]
    if not Steps.escape(a, e, v) then
        return
    end
    if m then
        e.guess = { move = move, sure = sure, x = p.x, y = p.y, time = a.time }
        m.pending = e
    end
    return e
end

-- Was the guess right? A player who went another way fooled the machine, if it was
-- sure of itself.
local function judge(a, m, e)
    local p, g = a.player, e.guess
    local went, far = M.move(g.x, g.y, p.x, p.y)
    if went ~= "still" then
        -- A flight from the claw tells more than any other move.
        learn(m, g, went, far, M.lead(a.chart.plan))
    end
    m.total = m.total + 1
    if e.damaged or went == g.move or went == "still" then
        m.right, m.row = m.right + 1, 0
        if e.damaged and went == g.move then
            a.caught = { time = a.time, x = p.x, y = p.y, move = went }
        end
        return
    elseif g.sure < rule.sure then
        return
    end
    m.row, m.fooled = m.row + 1, (m.fooled or 0) + 1
    Power.charge(a, rule.power)
    a.misread = { time = a.time, x = p.x, y = p.y, row = m.row }
    if m.row >= rule.row then
        -- Three in a row are too much for it. It skips one bar.
        m.row, m.stuns = 0, (m.stuns or 0) + 1
        a.stun = { time = a.time, stop = a.time + 4 * (a.chart.plan.beat or 0.45) }
    end
end

--- Watch the player, ten times a second.
function M.observe(a, scene)
    local m, p, t = a.coach.mind, a.player, a.time
    local e = m.pending
    if e and t >= e.stop - 0.02 then
        judge(a, m, e)
        m.pending = nil
    end
    local list, lead = m.path, M.lead(a.chart.plan)
    local last = list[#list]
    if last and (t < last.time or t > last.time + 0.4) then
        list, last = {}, nil
        m.path, m.learned = list, nil
    end
    -- Rests and the flight through the gates ask for other moves than a pattern.
    if a.frozen or not scene or scene.special then
        m.path, m.learned = {}, nil
        return
    elseif last and t < last.time + 0.0999 then
        return
    end
    list[#list + 1] = { time = t, x = p.x, y = p.y }
    while t - list[1].time > 2 * lead + 0.2 do
        table.remove(list, 1)
    end
    local from = past(m, t - lead)
    if from and (not m.learned or t >= m.learned + lead / 3 - 0.001) then
        m.learned = t
        local move, far = M.move(from.x, from.y, p.x, p.y)
        if move ~= "still" then
            learn(m, from, move, far, lead)
        end
    end
end

--- Does the machine sit out this moment?
function M.stunned(a, t)
    return a.stun and t >= a.stun.time and t < a.stun.stop or false
end

--- One sentence for the result screen.
function M.story(a)
    local m = a.coach and a.coach.mind
    if not m or m.total < 3 then
        return
    end
    local most
    for _, move in ipairs(M.moves) do
        most = (not most or m.fled[move] > m.fled[most]) and move or most
    end
    local habit = ({
        left = "You fled left most",
        right = "You fled right most",
        up = "You fled up most",
        down = "You fled down most",
    })[most]
    return string.format("It guessed %d of %d moves. %s", m.right, m.total, habit)
end

return M
