package.path = "./src/game/?.lua;" .. package.path
local Risk = require("music_run.risk")
local Runtime = require("music_run.runtime")
local D = require("music_run.director")
local json = require("vendor.json")
local function bytes(path)
    local f = assert(io.open(path, "rb"))
    local b = f:read("*a")
    f:close()
    return b
end
local bundled = bytes("src/game/assets/risk17.json")
local model = assert(Risk.decode(bundled))
assert(model.songs == 32)
assert(not Risk.decode("bad"))
assert(not Risk.decode(bytes("src/game/assets/risk16.json")))
assert(not Risk.decode('{"version":5,"nodes":[[1,0,1,1]],"targets":[0,0,0,0,0]}'))
assert(not Risk.decode('{"version":4,"nodes":[[1,0,1,1]],"targets":[0,0,0,0,0]}'))
local c = Runtime.prepare(
    json.decode(
        bytes(
            "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
        )
    )
)
c.barrage = true
local a = Runtime.new(c, 0, 60, false, nil, model)
for _, kind in ipairs({ "gate", "fan", "cross", "flow", "pulse", "beam", "predict", "tiles", "ring" }) do
    local v = Risk.vector(a, 1, kind, 1, Runtime.value)
    local r = Risk.predict(model, v)
    assert(#v == 55 and r >= 0 and r <= 1)
end
a.immune = 100
Runtime.update(a, 60, 0, 0)
assert(a.level == 5 and a.risk and a.time == 60)
local function sparse(_, k)
    return k == "vocals" and 0.85 or 0.05
end
local kind, _, shots, pair = D.choose(a, { kind = "tiles", time = 35 }, 3, 0.9, sparse)
assert(kind == "flow" and not shots and not pair)
local music = {
    fps = 1,
    sections = { { time = 19 }, { time = 23 } },
    features = {
        energy = { [24] = 1 },
        bass = { [24] = 1 },
    },
}
assert(D.levels(music, 0, 100)[2] == 19 and D.levels(music, 0, 100, true)[2] == 23)
local path = "src/game/assets/demo.ogg"
local rows = {}
love = {
    filesystem = {
        read = function(name)
            if name == "collection.json" then
                return json.encode(rows)
            end
            if name == "assets/risk17.json" then
                return bundled
            end
            return "invalid"
        end,
        getInfo = function()
            return nil
        end,
    },
}
assert(Risk.load().songs == 32)
local lib = require("library")
local s = { popular = true, links = { missing = "no-such-file.mp3" }, favorites = {}, recent = {} }
lib.refresh(s, 1)
assert(#s.catalog == 0)
rows[1] = { artist = "A", name = "B", path = path, audioId = "abc" }
s.links.extra = path
lib.refresh(s, 1)
assert(#s.catalog == 1 and s.catalog[1].name == "B")
print("PASS: trained model, transitions, vocal relief, local library and fallback")
