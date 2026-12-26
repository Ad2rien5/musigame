package.path = "./src/game/?.lua;" .. package.path
local sim = require("music_run.runtime")
local json = require("vendor.json")
local bot = require("scripts.run_bot")
local f = assert(io.open(arg[1], "r"))
local c = sim.compile(json.decode(f:read("*a")), nil, arg[1])
f:close()
c.barrage = true
-- A non-dying traversal counts the generated level. Bot results below
-- use the live health budget and automatically selected window.
local a = sim.new(c, c.selectedStart, c.duration, true)
a.immune = c.duration + 1
sim.update(a, c.duration, 0, 0)
local sum, variation = 0, 0
for i, v in ipairs(c.features.energy) do
    sum = sum + v
    variation = variation + math.abs(v - (c.features.energy[i - 1] or v))
end
local n = #c.features.energy
local report = {
    audioId = c.audioId,
    bpm = c.bpm,
    duration = c.duration,
    start = c.selectedStart,
    meanEnergy = sum / n,
    meanEnergyChange = variation / n,
    attacks = a.stats.kinds,
    rejectedRoutes = a.stats.rejected,
    skipped = a.stats.skipped,
    bots = {},
}
for _, name in ipairs({ "still", "corner", "right", "guided" }) do
    local hits, g = bot(c, name ~= "still" and name)
    report.bots[name] = {
        hits = hits,
        seconds = g.time - g.from,
        level = g.level,
        grazes = g.score.grazes,
        score = g.score.points,
    }
end
print(json.encode(report))
