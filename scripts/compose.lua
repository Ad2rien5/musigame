-- Let the AI write the attacks of bundled songs: lua scripts/compose.lua king rag ...
-- Songs are designed one after the other, because each has to differ from all others.
package.path = "./src/game/?.lua;./?.lua;" .. package.path
local json = require("vendor.json")
local Composer = require("music_run.composer")
local Themes = require("music_run.themes")
local sim = require("music_run.runtime")
local path = "src/game/assets/themes.json"

local function read(name)
    local f = io.open(name, "rb")
    local bytes = f and f:read("*a")
    if f then
        f:close()
    end
    return bytes
end
local known = json.decode(read(path) or "{}")
local ids = {}
for _, x in ipairs(json.decode(read("src/game/assets/catalog.json"))) do
    ids[x.id] = x.audioId
end

local function song(id)
    local raw, cache = assert(read("src/game/assets/mr-" .. id .. "-htdemucs-1.json"), "no map"), {}
    return function(mode)
        if not cache[mode] then
            local c = json.decode(raw)
            c.mode, c.themes = mode, false
            cache[mode] = sim.compile(c)
        end
        return cache[mode]
    end
end

for _, name in ipairs(arg) do
    known[assert(ids[name], "unknown song " .. name)] = nil
end
for _, name in ipairs(arg) do
    local id = ids[name]
    local others, order = {}, {}
    for other in pairs(known) do
        order[#order + 1] = other
    end
    table.sort(order)
    for _, other in ipairs(order) do
        local mark = song(other)("normal").plan.signature
        others[#others + 1] = { look = Composer.look(known[other].main, mark), of = "main" }
        others[#others + 1] = { look = Composer.look(known[other].chorus, mark), of = "chorus" }
    end
    local time = os.clock()
    local x = assert(Composer.design(song(id), id, others), "no themes for " .. name)
    known[id] = x
    print(
        string.format(
            "%-8s %s | %s   %d tried, %.0f s",
            name,
            Themes.name(x.main),
            Themes.name(x.chorus),
            x.tried,
            os.clock() - time
        )
    )
    io.stdout:flush()
end

-- Sorted keys keep the file the same on every computer.
local function write(x)
    if type(x) == "number" then
        return string.format("%.4g", x)
    elseif type(x) ~= "table" then
        return json.encode(x)
    end
    local keys, out = {}, {}
    for k in pairs(x) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    for i, k in ipairs(keys) do
        out[i] = json.encode(k) .. ":" .. write(x[k])
    end
    return "{" .. table.concat(out, ",") .. "}"
end
local target = os.getenv("OUT") or path
local f = assert(io.open(target, "wb"))
f:write(write(known), "\n")
f:close()
