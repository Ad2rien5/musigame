-- Only observations known before the warning can enter the predictor.
local R = {}
local names = { "fan", "pulse", "cross", "predict", "gate", "ring", "flow", "beam", "tiles" }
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
        or m.version ~= 1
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
            and n[1] <= 21
            and valid(n[3], depth + 1)
            and valid(n[4], depth + 1)
    end
    if valid(1, 1) then
        return m
    end
end
function R.load()
    return R.decode(love.filesystem.read("risk13.json"))
        or R.decode(love.filesystem.read("assets/risk13.json"))
end
return R
