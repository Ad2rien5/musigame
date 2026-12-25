local cfg = require("config.balance")
local floor = math.floor

--- Forecast a 32 x 18 occupancy grid, including pending volleys.
--- A 50-unit diagonal takes 114 ms at walking speed, below our 125 ms step.
return function(a, candidate, zone)
    local p = a.player
    local start = 1 + floor(p.x / 50) + 32 * floor(p.y / 50)
    local reachable = { [start] = true }
    local groups = {}
    for _, g in ipairs(a.groups) do
        groups[#groups + 1] = g
    end
    for _, g in ipairs(a.warnings) do
        groups[#groups + 1] = g
    end
    if candidate then
        groups[#groups + 1] = candidate
    end
    zone = zone or a.zone
    for k = 1, cfg.horizon * 8 do
        local t = a.time + k / 8
        local blocked = {}
        local function mark(x, y, r)
            for row = math.max(0, floor((y - r) / 50)), math.min(17, floor((y + r) / 50)) do
                for col = math.max(0, floor((x - r) / 50)), math.min(31, floor((x + r) / 50)) do
                    blocked[1 + row * 32 + col] = true
                end
            end
        end
        if zone and zone.start <= t and t <= zone.stop then
            mark(zone.x, zone.y, zone.radius + 12)
        end
        for _, g in ipairs(groups) do
            if t >= g.start and t < g.stop then
                local dt = (t - math.max(a.time, g.start)) * (a.static and 1 or a.beat.base)
                for _, e in ipairs(g.shots or {}) do
                    mark(e.x + dt * e.vx, e.y + dt * e.vy, e.size + 18)
                end
            end
        end
        local nextSet = {}
        for cell in pairs(reachable) do
            local x = (cell - 1) % 32
            for dy = -32, 32, 32 do
                for dx = -1, 1 do
                    local to = cell + dx + dy
                    if x + dx >= 0 and x + dx < 32 and to >= 1 and to <= 576 and not blocked[to] then
                        nextSet[to] = true
                    end
                end
            end
        end
        if not next(nextSet) then
            return false
        end
        reachable = nextSet
    end
    return true
end
