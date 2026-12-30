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
local one, two = Composer.design(fresh, id), Composer.design(fresh, id)
assert(one and one.main.from == two.main.from and one.tried == two.tried)
assert(Themes.name(one.main) == Themes.name(two.main) and Themes.name(one.chorus) == Themes.name(two.chorus))
print("PASS design: the same song always gets the same attacks")
