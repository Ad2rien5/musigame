-- The parts of one attempt, survived or not, and where to start again after a loss.
local M = {}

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
