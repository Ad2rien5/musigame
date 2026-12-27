package.path = "./src/game/?.lua;" .. package.path
local Habits = require("music_run.habits")
-- The player model finds a weak machine after a few runs, stays close to the
-- average before that, and starts over when its file is broken.
local scene = function(i, name)
    return { time = 30 * i, stop = 30 * i + 30, machine = name }
end
local plan = {
    profile = { difficulty = 3 },
    scenes = { scene(0, "turntable"), scene(1, "drumkit"), scene(2, "equalizer") },
}
local p = Habits.new()
for run = 1, 6 do
    local marks = {}
    for k = 1, 3 do
        marks[k] = { time = 30 + 5 * k, kind = "hit", source = "drumkit", side = "left" }
    end
    Habits.observe(
        p,
        {
            chart = { plan = plan },
            from = 0,
            time = 90,
            memory = { marks = marks },
            moves = { left = 30, right = 40, still = 20 },
        }
    )
    assert(run > 1 or Habits.ratios(p).drumkit < 2)
end
local cast, ratios = { "turntable", "drumkit", "equalizer" }, Habits.ratios(p)
assert(p.runs == 6 and Habits.weakest(ratios, cast) == "drumkit" and ratios.turntable < 1)
assert(Habits.reason(p, cast):find("Shockwave") and Habits.reason(p, cast):find("left"))
assert(Habits.drift(ratios, ratios) == 0 and Habits.drift({}, ratios) > 0.4)
for _, bad in ipairs({
    1,
    {},
    { version = 1, runs = 2, machines = { ghost = {} } },
    { version = 1, runs = 2, machines = {} },
}) do
    assert(Habits.check(bad).runs == 0)
end
assert(Habits.check(p) == p)
print("PASS: player model")
