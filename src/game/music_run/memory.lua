-- Session-local patterns. Never write player-dependent geometry into a cached chart.
local M = {}

function M.new(c, start, finish, full)
    local m =
        { parts = {}, checkpoints = { start }, events = {}, retries = 0, hits = 0, clean = 0, index = 1 }
    local sources = {}
    local function add(time, id)
        if time >= finish then
            return
        end
        local prev = m.parts[#m.parts]
        if prev then
            prev.stop = time
        end
        local part = { time = time, stop = finish, id = id, events = {} }
        m.parts[#m.parts + 1] = part
        if full and time - m.checkpoints[#m.checkpoints] >= 15 then
            m.checkpoints[#m.checkpoints + 1] = time
        end
    end
    local sections = type(c.sections) == "table" and c.sections or {}
    add(start)
    if #sections == 0 then
        for t = start + 20, finish, 20 do
            add(t)
        end
    else
        for _, s in ipairs(sections) do
            if type(s) == "table" and type(s.time) == "number" and type(s.phrase) == "number" then
                if s.time <= start then
                    -- A clipped first phrase cannot teach the whole pattern.
                    m.parts[1].id = s.phrase
                    m.parts[1].partial = s.time < start
                elseif s.time > m.parts[#m.parts].time then
                    add(s.time, s.phrase)
                end
            end
        end
    end
    local i = 1
    for _, e in ipairs(c.gameplayEvents) do
        if e.time >= start and e.time < finish then
            while m.parts[i + 1] and e.time >= m.parts[i + 1].time do
                i = i + 1
            end
            local list = m.parts[i].events
            list[#list + 1] = e
        end
    end
    for _, p in ipairs(m.parts) do
        local motif = p.id and sources[p.id]
        if not motif and p.id and not p.partial and #p.events > 0 then
            motif = { slots = {}, visits = 0 }
            sources[p.id] = motif
        end
        if motif then
            motif.visits = motif.visits + 1
            p.visit = motif.visits
        end
        -- Preserve the current performance's accents. Match each learned slot
        -- to a distinct onset in order, even when the drum density changes.
        local count = #p.events
        if motif and p.visit > 1 then
            count = math.min(count, #motif.slots)
        end
        for j = 1, count do
            local k = count == 1 and 1 or 1 + math.floor((j - 1) * (#p.events - 1) / (count - 1) + 0.5)
            local e = p.events[k]
            local slot
            if motif then
                if p.visit == 1 then
                    motif.slots[j] = { kind = e.kind }
                end
                slot = motif.slots[j]
            end
            m.events[#m.events + 1] = {
                time = e.time,
                phrase = e.phrase,
                kind = slot and slot.kind or e.kind,
                slot = slot,
                visit = p.visit,
            }
        end
    end
    return m
end

function M.apply(item, e)
    local original = item.slot and item.slot.geometry
    if not original then
        return
    end
    for _, key in ipairs({ "angle", "spin", "flip", "row", "col", "shift", "gap", "offset" }) do
        e[key] = original[key]
    end
    e.reference = original.time
    if item.visit >= 3 then
        e.offset = e.offset * (item.visit % 2 == 0 and 1.08 or 0.92)
    end
end

function M.advance(m, t, hit)
    local p = m.parts[m.index]
    if hit and p and t >= p.stop and not m.parts[m.index + 1] then
        p.damaged = true
    end
    while p and t >= p.stop do
        if not p.damaged and not p.cleared then
            m.clean = m.clean + 1
            m.flash = p.stop
        end
        p.cleared = true
        m.index = m.index + 1
        p = m.parts[m.index]
    end
    if hit then
        m.hits = m.hits + 1
        if p then
            p.damaged = true
        end
    end
end

function M.retry(m, t)
    local start = m.checkpoints[1]
    for _, at in ipairs(m.checkpoints) do
        if at <= t then
            start = at
        end
    end
    m.index, m.flash, m.retries = 1, nil, m.retries + 1
    while m.parts[m.index].time < start do
        m.index = m.index + 1
    end
    return start
end
return M
