package.path = "./src/game/?.lua;" .. package.path
local T = require("music_run.timeline")
local J = require("vendor.json")
local id = string.rep("b", 64)
local function chart()
    return { audioId = id, duration = 8, fps = 2, features = { drums = {} }, beats = { 0.1, 0.2 }, bpm = 99 }
end
local grid = {
    timelineVersion = 3,
    audioId = id,
    beats = { 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5 },
    downbeats = { 1, 3, 5, 7 },
    regularity = 1,
    bpm = 120,
}
local structure = {
    timelineVersion = 3,
    audioId = id,
    segments = { { start = 0, ["end"] = 4, label = "verse" }, { start = 4, ["end"] = 8, label = "chorus" } },
}
love = {
    filesystem = {
        read = function(name)
            if name:find("beat") then
                return J.encode(grid)
            end
            return J.encode(structure)
        end,
    },
}
local c = chart()
T.attach(c)
assert(c.beatModel and c.bpm == 120 and c.songSections[2].label == "Chorus")
grid.preferStem = true
c = chart()
T.attach(c)
assert(c.bpm == 99 and c.structureModel)
grid.preferStem = false
grid.beats[2] = 0.5
structure.audioId = "wrong"
c = chart()
T.attach(c)
assert(c.bpm == 99 and not c.structureModel)
grid.beats = { 0, 0.5, 1, 1.5 }
c.features.drums = { 0, 0, 0, 1, 1, 1, 1 }
T.attach(c)
assert(c.bpm == 99)
love.filesystem.read = function()
    return "{"
end
T.attach(c)
assert(c.bpm == 99)
print("PASS: optional timing layers, independent validation and fallback")
