package.path = "./src/game/?.lua;" .. package.path
local Risk = require("music_run.risk")
local D = require("music_run.director")
local json = require("vendor.json")
local function bytes(path)
    local f = assert(io.open(path, "rb"))
    local b = f:read("*a")
    f:close()
    return b
end
local node = '{"version":%d,"nodes":[[1,0.5,2,3],[0,0.1],[0,0.9]]}'
local model = assert(Risk.decode(node:format(6), 6, 24))
assert(Risk.predict(model, { 0 }) == 0.1 and Risk.predict(model, { 1 }) == 0.9)
assert(not Risk.decode("bad", 6, 24) and not Risk.decode(nil, 6, 24))
assert(not Risk.decode(node:format(5), 6, 24))
-- A tree that points at itself or at an unknown input is refused.
assert(not Risk.decode('{"version":6,"nodes":[[1,0,1,1]]}', 6, 24))
assert(not Risk.decode('{"version":6,"nodes":[[25,0,2,2],[0,0.5]]}', 6, 24))
-- Who keeps flying to one side is recognized, and two hits in a row ask for help.
local a = {
    director = { samples = {}, vx = 0, vy = 0 },
    memory = { hits = 0 },
    player = { x = 0, y = 360 },
}
for i = 0, 15 do
    a.player.x, a.time = 300 + i * 30, i * 0.1
    D.observe(a)
end
assert(a.director.style == "right drift" and a.director.vx > 200)
a.memory.hits, a.time = 2, 1.7
D.observe(a)
assert(a.director.recovery and a.director.style == "recovering")
local path = "src/game/assets/demo.ogg"
local rows = {}
love = {
    filesystem = {
        read = function(name)
            if name == "collection.json" then
                return json.encode(rows)
            end
            return "invalid"
        end,
        getInfo = function()
            return nil
        end,
    },
}
local lib = require("library")
local s = { popular = true, links = { missing = "no-such-file.mp3" }, favorites = {}, recent = {} }
lib.refresh(s, 1)
assert(#s.catalog == 0)
rows[1] = { artist = "A", name = "B", path = path, audioId = "abc" }
s.links.extra = path
lib.refresh(s, 1)
assert(#s.catalog == 1 and s.catalog[1].name == "B")
print("PASS: model files, habits of movement, local library and fallback")
