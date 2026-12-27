-- Reads the decision tree that analysis/train.py writes and asks it for a chance.
local R = {}

--- The chance of a hit for one situation.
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

--- Read a tree. `version` and `inputs` say which one is expected.
function R.decode(bytes, version, inputs)
    local ok, m = pcall(require("vendor.json").decode, bytes or "")
    if not ok or type(m) ~= "table" or m.version ~= version or type(m.nodes) ~= "table" then
        return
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
            and n[1] <= inputs
            and valid(n[3], depth + 1)
            and valid(n[4], depth + 1)
    end
    if valid(1, 1) then
        return m
    end
end
return R
