local D = require("music_run.director")
local S = {}
local function clamp(n, l, h)
    return math.max(l, math.min(h, n))
end
-- Endpoints are locked once at telegraph time. The shared motion clock
-- changes distance travelled without steering the attack after the warning.
function S.new(a, item, kind, level, energy, value)
    local p, d = a.player, a.director
    local lead = kind == "predict" and 0.32 or 0
    local x, y = clamp(p.x + lead * d.vx, 80, 1200), clamp(p.y + lead * d.vy, 88, 632)
    local side = x < 640 and 1210 or 70
    local count = math.floor((3 + level + 4 * energy) * (d.recovery and 0.55 or 1))
    local e = {
        kind = kind,
        time = item.time,
        life = 2.04,
        stop = item.time + 2.04,
        shots = {},
        grazed = {},
        speed = D.speed[level],
        origin = value(a.chart, "motion", item.time),
    }
    if item.slot and item.slot.paths then
        e.shots = item.slot.paths
        return e
    end
    local function add(sx, sy, tx, ty)
        local dx, dy = tx - sx, ty - sy
        local len = math.max(1, math.sqrt(dx * dx + dy * dy))
        e.shots[#e.shots + 1] = { x = sx, y = sy, dx = dx / len, dy = dy / len }
    end
    local n = math.min(math.floor((D.caps[level] - 1) / 2), math.max(1, math.floor(count / 2)))
    for j = 0, 2 * n do
        local i = math.ceil(j / 2) * (j % 2 == 0 and 1 or -1)
        if kind == "pulse" then
            local yy = y + 96 * i
            if yy >= 78 and yy <= 642 then
                add(side, yy, x, yy)
            end
        elseif kind == "cross" then
            local sy = j % 2 == 0 and 78 or 642
            add(clamp(x + i * 102, 72, 1208), sy, x + i * 54, y)
        elseif kind == "predict" then
            add(side, 360 + i * 26, x, y + i * 60)
        else
            add(side, 360, x, y + i * 108)
        end
    end
    return e
end
function S.shape(e, t, motion)
    local dist = 505 * e.speed * (0.54 * (t - e.time) + 0.46 * math.max(0, motion - e.origin))
    return { shots = e.shots, distance = dist }
end
function S.distance(h, b, x, y)
    return (x - b.x - b.dx * h.distance) ^ 2 + (y - b.y - b.dy * h.distance) ^ 2
end
--- Bent shots are stored in parts. Only the part flying right now is real.
function S.live(h, b)
    return not b.out or h.clock < b.out and h.clock >= (b.from or 0)
end
function S.danger(h, x, y, pad)
    -- Build a cell index only for frames queried repeatedly by the planner.
    if #h.shots >= 12 and pad <= 40 then
        h.queries = (h.queries or 0) + 1
        if h.queries >= 4 then
            if not h.grid then
                local grid = {}
                for _, b in ipairs(h.shots) do
                    if S.live(h, b) then
                        local k = math.floor((b.x + b.dx * h.distance) / 64)
                            + 64 * math.floor((b.y + b.dy * h.distance) / 64)
                        grid[k] = grid[k] or {}
                        grid[k][#grid[k] + 1] = b
                    end
                end
                h.grid = grid
            end
            local r = 7 + pad
            for j = math.floor((y - r) / 64), math.floor((y + r) / 64) do
                for i = math.floor((x - r) / 64), math.floor((x + r) / 64) do
                    local cell = h.grid[i + j * 64]
                    if cell then
                        for _, b in ipairs(cell) do
                            if S.distance(h, b, x, y) < r * r then
                                return true
                            end
                        end
                    end
                end
            end
            return false
        end
    end
    for _, b in ipairs(h.shots) do
        if S.live(h, b) and S.distance(h, b, x, y) < (7 + pad) ^ 2 then
            return true
        end
    end
    return false
end
function S.graze(a, e, h)
    local s = a.score
    for i, b in ipairs(e.barrage and h.shots or e.shots) do
        local r = S.live(h, b) and S.distance(h, b, a.player.x, a.player.y) or math.huge
        -- Wait for the shot to leave the near zone. Direct hits never award a graze.
        if r < (e.barrage and 11 or 14) ^ 2 or e.shots and e.shots[i].gone then
            e.grazed[i] = true
        elseif r <= 32 ^ 2 and not e.grazed[i] then
            e.grazed[i] = "near"
        elseif r > 32 ^ 2 and e.grazed[i] == "near" and a.time >= a.immune then
            e.grazed[i] = true
            s.grazes = s.grazes + 1
            if a.chart and a.chart.plan then
                require("music_run.score").graze(a)
            else
                s.points = s.points + 25 * s.mult
            end
            a.spark = a.time
        end
    end
end
return S
