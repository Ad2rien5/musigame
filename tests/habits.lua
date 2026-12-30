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

-- The next song fits the player: calmer after many hits, fuller after none, sooner fuller
-- than calmer. Every mode has its own factor, and Hell stays as it is.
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
    play(weak, 20, "easy")
    play(strong, 0, "normal")
    local down, up = 1 - weak.fit.easy, strong.fit.normal - 1
    assert(down > 0 and up > 2 * down and up <= 0.13, "one run changes nothing or too much")
    for _ = 1, 9 do
        play(weak, 20, "easy")
        play(strong, 0, "normal")
        play(hard, 12, "hell")
    end
    assert(Habits.tuned(weak, "easy") == 0.9 and Habits.told(0.9):find("calmer"))
    assert(Habits.tuned(strong, "normal") == 1.35 and Habits.told(1.35):find("fuller"))
    assert(
        Habits.tuned(weak, "normal") == 1 and Habits.tuned(strong, "easy") == 1,
        "a mode changed another one"
    )
    assert(Habits.tuned(weak, "hell") == 1 and Habits.tuned(hard, "easy") == 1)
    -- One factor for all modes is from an older game. Everything else in the file stays.
    local old = Habits.new()
    old.fit, old.tuned, old.runs = nil, 0.8, 22
    old.machines = { own = { hits = 56, expected = 14 } }
    local x = Habits.check(old)
    assert(x.runs == 22 and x.machines.own.hits == 56 and not x.tuned)
    assert(Habits.tuned(x, "easy") == 1 and Habits.tuned(x, "normal") == 1)
    x.fit = { easy = 0 / 0, normal = 9 }
    x = Habits.check(x)
    assert(x.fit.easy == 1 and x.fit.normal == 1.35)
end
print("PASS: player model")
