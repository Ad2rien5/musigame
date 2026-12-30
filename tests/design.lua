package.path = "./src/game/?.lua;./?.lua;" .. package.path
local json = require("vendor.json")
local sim = require("music_run.runtime")
local Composer = require("music_run.composer")
local Themes = require("music_run.themes")
local balance = require("music_run.balance")
local function read(name)
    local f = assert(io.open(name, "rb"))
    local bytes = f:read("*a")
    f:close()
    return bytes
end

-- The search is repeatable. A small one is enough to see that.
local id = "94cfd23eb13868440b8be4ed0e089ac744cd54be7eb19fa352edf7daf4a7b440"
local cache = {}
local function fresh(mode)
    if not cache[mode] then
        local c = json.decode(read("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
        c.mode, c.themes = mode, false
        cache[mode] = sim.compile(c)
        assert(cache[mode].plan.scenes[1].theme == nil)
        assert(cache[mode].plan.last and cache[mode].plan.finale, "a new song has no finale")
    end
    return cache[mode]
end
Composer.crowd, Composer.rounds, balance.fit.tries = 3, 1, 1
-- Both searches run at the same time, each in its own process. That halves the wait
-- and shows that nothing is left over from the first one.
if arg[1] == "one" then
    local one = assert(Composer.design(fresh, id))
    print(json.encode(one))
    return
end
local command = string.format('"%s" tests/design.lua one', arg[-1])
if package.config:sub(1, 1) == "\\" then
    command = '"' .. command .. '"'
end
local first, second = assert(io.popen(command)), assert(io.popen(command))
local one, two = json.decode(first:read("*a")), json.decode(second:read("*a"))
first:close()
second:close()
assert(one.main and one.tried > 0)
local function same(x, y, path)
    assert(type(x) == type(y), path)
    if type(x) ~= "table" then
        assert(x == y, path)
        return
    end
    for k, v in pairs(x) do
        same(v, y[k], path .. "." .. tostring(k))
    end
    for k in pairs(y) do
        assert(x[k] ~= nil, path .. "." .. tostring(k))
    end
end
same(one, two, "song")
assert(Themes.name(one.main) == Themes.name(two.main) and Themes.name(one.chorus) == Themes.name(two.chorus))
print("PASS design: the same song always gets the same attacks")
