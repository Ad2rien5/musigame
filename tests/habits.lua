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
    Habits.observe(p, {
        chart = { plan = plan },
        from = 0,
        time = 90,
        memory = { marks = marks },
        moves = { left = 30, right = 40, still = 20 },
    })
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

-- The next song fits the player: calmer after many hits, fuller after none, never by more
-- than a fifth. Hell stays as it is, and files from before start close to the middle.
do
    local function play(q, hits, mode)
        local marks = {}
        for k = 1, hits do
            marks[k] = { time = k, kind = k % 2 == 0 and "hit" or "rescue", source = "own" }
        end
        local chart = { plan = plan, mode = mode }
        return Habits.observe(q, { chart = chart, from = 0, time = 120, memory = { marks = marks } })
    end
    local weak, strong, hard = Habits.new(), Habits.new(), Habits.new()
    assert(Habits.tuned(weak, "easy") == 1 and not Habits.told(1))
    play(weak, 10, "easy")
    local once = Habits.tuned(weak, "easy")
    assert(once < 1 and once >= 0.8, "one bad run changes nothing or too much")
    for _ = 1, 9 do
        play(weak, 10, "easy")
        play(strong, 0, "normal")
        play(hard, 12, "hell")
    end
    assert(Habits.tuned(weak, "normal") == 0.8 and Habits.told(0.8):find("calmer"))
    assert(Habits.tuned(strong, "easy") == 1.2 and Habits.told(1.2):find("fuller"))
    assert(Habits.tuned(weak, "hell") == 1 and Habits.tuned(hard, "easy") == 1)
    local old = Habits.new()
    old.tuned, old.machines = nil, { own = { hits = 56, expected = 14 } }
    local x = Habits.tuned(Habits.check(old), "easy")
    assert(x > 0.8 and x < 0.95, "old hits count too much: " .. x)
    old.tuned = 0 / 0
    assert(Habits.tuned(Habits.check(old), "easy") >= 0.8)
end
print("PASS: player model")
