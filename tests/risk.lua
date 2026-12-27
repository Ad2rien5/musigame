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
local music = { fps = 1, sections = { { time = 19 }, { time = 23 } } }
assert(D.levels(music, 0, 100)[2] == 19)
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
print("PASS: model files, transitions, local library and fallback")
