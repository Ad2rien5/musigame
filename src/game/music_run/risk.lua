local balance = require("music_run.balance")
-- Only observations known before the warning can enter the predictor.
local R = {}
local names = {
    "fan",
    "pulse",
    "cross",
    "predict",
    "gate",
    "ring",
    "flow",
    "beam",
    "tiles",
    "hunter",
    "orbit",
    "intercept",
    "echo",
    "swarm",
    "sentinel",
}
function R.vector(a, t, kind, level, value)
    local d = a.director
    local x = {
        level,
        value(a.chart, "energy", t),
        value(a.chart, "kick", t),
        value(a.chart, "bass", t),
        value(a.chart, "snare", t),
        value(a.chart, "hat", t),
        math.sqrt(d.vx ^ 2 + d.vy ^ 2) / 430,
        math.abs(a.player.x - 640) / 576,
        math.abs(a.player.y - 360) / 288,
        d.style == "camping" and 1 or 0,
        d.style == "circle" and 1 or 0,
        d.recovery and 1 or 0,
    }
    for _, name in ipairs(names) do
        x[#x + 1] = kind == name and 1 or 0
    end
    local density, eta = 0, 4
    local nearest, closing, open = 1, 0, 8
    for _, e in ipairs(a.active) do
        if e.shots then
            local shape = require("music_run.runtime").shape(a.chart, e, math.max(a.time, e.time))
            for _, b in ipairs(shape.shots) do
                local dx, dy =
                    a.player.x - b.x - b.dx * shape.distance, a.player.y - b.y - b.dy * shape.distance
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist < 145 then
                    density = density + 1
                end
                local speed = b.speed or 505
                local approach = (dx * (b.dx * speed - d.vx) + dy * (b.dy * speed - d.vy)) / math.max(1, dist)
                if approach > 0 then
                    eta = math.min(eta, dist / approach)
                end
                if dist < nearest * 1280 then
                    nearest = dist / 1280
                    closing = approach / 1000
                end
            end
        end
    end
    local sim = require("music_run.runtime")
    for j = 1, 8 do
        local u, v = a.player.x + 80 * math.cos(j * math.pi / 4), a.player.y + 80 * math.sin(j * math.pi / 4)
        local blocked = u < 72 or u > 1208 or v < 80 or v > 640
        for _, e in ipairs(a.active) do
            if
                a.time + 0.2 >= e.time
                and a.time + 0.2 < e.stop
                and sim.danger(e.kind, sim.shape(a.chart, e, a.time + 0.2), u, v, 15)
            then
                blocked = true
            end
        end
        if blocked then
            open = open - 1
        end
    end
    x[28], x[29], x[30], x[31] = nearest, closing, open / 8, value(a.chart, "pulse", t)
    x[32], x[33] = density, eta
    for _, name in ipairs(require("music_run.barrage").names) do
        x[#x + 1] = kind == name and 1 or 0
    end
    local q = a.proposal
    local p = q and q.phase
    x[43] = p and p.norm or 0
    x[44] = p and p.slope or 0
    x[45] = p and p.speed or 1
    x[46] = p and q.impactTime - a.time or 0
    x[47] = p and q.repetition or 0
    x[48] = math.min(1, (a.time - a.immune + balance.immunity) / 10)
    x[49] = a.score and a.score.grazes / math.max(1, a.time - a.from) or 0
    x[50] = value(a.chart, "tempo", t)
    x[51] = a.chart.regularity or 0
    x[52] = q and q.downbeat and 1 or 0
    x[53] = q and q.power or 0
    x[54] = q and q.voice or 0
    x[55] = p and p.peak and 1 or 0
    return x
end
function R.predict(model, x)
    local i = 1
    for _ = 1, 12 do
        local node = model.nodes[i]
        if not node then
            return nil
        end
        if node[1] == 0 then
            return node[2]
        end
        i = x[node[1]] <= node[2] and node[3] or node[4]
    end
end
function R.decode(bytes)
    local ok, m = pcall(require("vendor.json").decode, bytes or "")
    if
        not ok
        or type(m) ~= "table"
        or m.version ~= 5
        or type(m.nodes) ~= "table"
        or type(m.targets) ~= "table"
    then
        return
    end
    for i = 1, 5 do
        local t = m.targets[i]
        if type(t) ~= "number" or t < 0 or t > 1 then
            return
        end
    end
    local function valid(i, depth)
        if depth > 10 or type(i) ~= "number" then
            return false
        end
        local n = m.nodes[i]
        if type(n) ~= "table" or type(n[2]) ~= "number" then
            return false
        end
        if n[1] == 0 then
            return n[2] >= 0 and n[2] <= 1
        end
        return type(n[1]) == "number"
            and n[1] % 1 == 0
            and n[1] >= 1
            and n[1] <= 55
            and valid(n[3], depth + 1)
            and valid(n[4], depth + 1)
    end
    if valid(1, 1) then
        return m
    end
end
function R.load()
    return R.decode(love.filesystem.read("risk17.json"))
        or R.decode(love.filesystem.read("assets/risk17.json"))
end
return R
