package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local D = require("music_run.designer")
local O = require("music_run.orchestra")
local Route = require("music_run.route")
local J = require("vendor.json")
-- The earlier machines stay tested although the game now plays steps.
local function classic(c)
    c.classic = true
    return c
end
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local raw = f:read("*a")
f:close()
-- Real players are slow, so most of the search is tested with made-up hits. One
-- draft is played for real.
local function search(report)
    local c = M.compile(classic(J.decode(raw)))
    local function play(jobs)
        local list = {}
        for i, job in ipairs(jobs) do
            list[i] = {}
            for k, g in ipairs(job[1].scenes) do
                list[i][k] = (#g.machine + #g.guest * k + math.floor(10 * job[2].delay)) % 3
            end
        end
        return list
    end
    return c, D.search(c, report, { drafts = 40, trials = 5, repairs = 6, play = play })
end
do
    local g = M.compile(classic(J.decode(raw)))
    local design = { scenes = {} }
    for i, s in ipairs(g.plan.slots) do
        design.scenes[i] = { machine = g.plan.cast[1], guest = "none", mirror = i % 2 == 0 }
    end
    local hits = D.run(g, design, { delay = 0.25, x = 305, y = 215 })
    assert(#hits == #g.plan.slots and g.plan.design == design)
    for _, n in ipairs(hits) do
        assert(n >= 0 and n % 1 == 0)
    end
end
-- The same recording always gets the same level, and it survives being stored.
local steps = 0
local c, result = search(function()
    steps = steps + 1
end)
local _, again = search()
assert(J.encode(result.design) == J.encode(again.design) and result.value == again.value)
assert(steps >= 5 and result.drafts >= 41 and result.played >= 2 and result.plays >= 2 * result.played)
assert(result.value > 0 and result.value <= 1 and D.weights and type(result.why) == "string")
local saved = J.decode(J.encode(result))
local other = M.compile(classic(J.decode(raw)))
local plain = other.plan.events
assert(D.valid(other, saved))
M.redesign(other, saved.design)
assert(#other.plan.events == #c.plan.events)
for i, q in ipairs(other.plan.events) do
    local p = c.plan.events[i]
    assert(q.time == p.time and q.machine == p.machine and q.pattern == p.pattern)
end
-- Without a design the song's own level comes back unchanged.
M.redesign(other, nil)
assert(#other.plan.events == #plain)
-- Damaged or outdated files are refused.
for _, change in ipairs({
    function(x)
        x.fingerprint = "old"
    end,
    function(x)
        x.design.scenes[2].machine = "laser"
    end,
    function(x)
        x.design.scenes[2].guest = "dragon"
    end,
    function(x)
        table.remove(x.design.scenes)
    end,
}) do
    local bad = J.decode(J.encode(result))
    change(bad)
    assert(not D.valid(other, bad))
end
assert(not D.valid(other, nil) and not D.valid(other, {}))
-- A player who leaves ends the search at once.
local count = 0
search(function(_, played)
    count = played
    return "quit"
end)
assert(count == 6, count)
-- Any design keeps the way out open, the calm opening and the song's own climax.
for star = 1, 5 do
    local g = M.compile(classic(J.decode(raw)))
    g.plan.profile.difficulty = star
    M.redesign(g, nil)
    local cast, guests = O.choices(g.plan)
    for take = 1, 3 do
        local scenes = {}
        for i, s in ipairs(g.plan.slots) do
            scenes[i] = {
                machine = cast[1 + (i * take + take) % #cast],
                guest = guests[1 + (i + take) % #guests],
                special = ({ "rush", "cover", "spot" })[1 + (i + take) % 5],
                mirror = (i * take) % 2 == 0,
            }
            assert(not s.fixed or not next(s.allows))
        end
        M.redesign(g, { scenes = scenes })
        assert(g.plan.scenes[1].machine == g.plan.cast[1] and g.plan.climax.machine == g.plan.cast[1])
        assert(not g.plan.scenes[1].special and not g.plan.scenes[1].guest and not g.plan.climax.special)
        local a = M.new(g, g.plan.start, g.duration)
        for k = 1, math.floor((a.finish - a.from) * 60) do
            local t = a.from + k / 60
            a.player.x, a.player.y = Route.at(g.plan.route, t)
            a.score.flow = 0
            M.update(a, t, 0, 0)
        end
        for name in pairs(a.damage or {}) do
            assert(name ~= "rush" and name ~= "cover" and name ~= "spot", "star " .. star .. " hit by " .. name)
        end
    end
end
print("PASS: drafts, jury, storage, refusal and safe designs")

-- The player model finds a weak machine after a few runs, stays close to the
-- average before that, and starts over when its file is broken.
do
    local Habits = require("music_run.habits")
    local scene = function(i, name)
        return { time = 30 * i, stop = 30 * i + 30, machine = name }
    end
    local plan = { profile = { difficulty = 3 }, scenes = { scene(0, "turntable"), scene(1, "drumkit"), scene(2, "equalizer") } }
    local p = Habits.new()
    for run = 1, 6 do
        local marks = {}
        for k = 1, 3 do
            marks[k] = { time = 30 + 5 * k, kind = "hit", source = "drumkit", side = "left" }
        end
        Habits.observe(p, { chart = { plan = plan }, from = 0, time = 90, memory = { marks = marks }, moves = { left = 30, right = 40, still = 20 } })
        assert(run > 1 or Habits.ratios(p).drumkit < 2)
    end
    local cast, ratios = { "turntable", "drumkit", "equalizer" }, Habits.ratios(p)
    assert(p.runs == 6 and Habits.weakest(ratios, cast) == "drumkit" and ratios.turntable < 1)
    assert(Habits.reason(p, cast):find("Shockwave") and Habits.reason(p, cast):find("left"))
    assert(Habits.drift(ratios, ratios) == 0 and Habits.drift({}, ratios) > 0.4)
    for _, bad in ipairs({ 1, {}, { version = 1, runs = 2, machines = { ghost = {} } }, { version = 1, runs = 2, machines = {} } }) do
        assert(Habits.check(bad).runs == 0)
    end
    assert(Habits.check(p) == p)
end
print("PASS: player model")
