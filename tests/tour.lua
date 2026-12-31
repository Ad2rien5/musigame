-- The way through the game: the tour with its tasks, the nine stars of a song, the
-- practice of the hardest part, and every key and button of the new screens.
package.path = "./src/game/?.lua;" .. package.path
local J = require("vendor.json")
local function read(path)
    local f = assert(io.open("src/game/" .. path, "rb"))
    local bytes = f:read("*a")
    f:close()
    return bytes
end
love = { filesystem = { read = function() end } }
local Tour, Score = require("music_run.tour"), require("music_run.score")
local songs, audio = J.decode(read("assets/catalog.json")), {}
for _, song in ipairs(songs) do
    audio[song.id] = song.audioId
end

-- Every bundled song has exactly one stop.
local order, seen = Tour.order(), {}
assert(#order == #songs)
for _, id in ipairs(order) do
    assert(audio[id] and not seen[id], id)
    seen[id] = true
end
assert(Tour.place("can").boss and Tour.place("can").city == 1 and not Tour.place("king").boss)
assert(not Tour.place("a song from the disk"))

-- The next stop moves on with every finished song, and waits at a boss for its task.
local ranks = {}
local function digest(id)
    return audio[id]
end
local function finish(id, mode)
    Score.earn(ranks, mode or "easy", audio[id], { done = true })
end
for i = 1, 3 do
    assert(Tour.next(ranks, digest) == order[i])
    finish(order[i], i == 2 and "hell" or "easy")
end
local run =
    { time = 60, from = 0, memory = { marks = { { kind = "hit", time = 25 }, { kind = "hit", time = 40 } } } }
finish("can")
local task = Tour.finish(ranks, "can", run, true)
assert(task.n == 25 and task.goal == 30 and not task.passed and Tour.next(ranks, digest) == "can")
run.time = 75
assert(not Tour.finish(ranks, "can", run, false).passed, "a lost song passed a city")
task = Tour.finish(ranks, "can", run, true)
assert(task.passed and task.fresh and Tour.next(ranks, digest) == order[5])
assert(not Tour.finish(ranks, "can", run, true).fresh and Tour.passed(ranks, 1))
assert(not Tour.finish(ranks, "king", run, true), "only a boss has a task")
assert(Tour.task("turca", { perfects = 7 }) == 3)
assert(Tour.task("rap", {}) == 0 and Tour.task("rap", { coach = { mind = { total = 9, right = 6 } } }) == 3)
assert(Tour.task("complex", { full = 1 }) == 1)
for i = 5, #order do
    finish(order[i])
end
for city = 2, 4 do
    ranks["tour18:" .. city] = true
end
assert(not Tour.next(ranks, digest), "the tour has no end")

-- Two stars open the next mode. What was left out is asked for at the end.
local r = {}
assert(Score.goal(r, "x") == "easy" and Score.total(r, "x").count == 0)
Score.earn(r, "easy", "x", { done = true, clean = true })
local mode, text = Score.goal(r, "x")
assert(mode == "normal" and text == "Normal: finish the song")
Score.earn(r, "normal", "x", { done = true, broke = true })
Score.earn(r, "hell", "x", { done = true, broke = true })
mode, text = Score.goal(r, "x")
assert(mode == "hell" and text:find("hits") and Score.total(r, "x").count == 6)
assert(Score.goal({ ["stars18:normal:y"] = { done = true, broke = true } }, "y") == "hell")
assert(Score.goal({ ["stars18:normal:y"] = { done = true } }, "y") == "normal")
for _, m in ipairs(Score.modes) do
    Score.earn(r, m, "x", { done = true, broke = true, clean = true })
end
assert(not Score.goal(r, "x") and Score.total(r, "x").count == 9)

-- The best run: further is better, then points.
assert(Score.keep(r, "easy", "x", { points = 900, share = 0.5, hits = 6 }))
assert(not Score.keep(r, "easy", "x", { points = 5000, share = 0.4, hits = 6 }))
assert(Score.keep(r, "easy", "x", { points = 100, share = 1, hits = 3 }))
assert(Score.best(r, "easy", "x").points == 100 and not Score.best(r, "hell", "x"))
assert(not Score.best({ ["best18:easy:x"] = "broken" }, "easy", "x"))

-- Practice: it takes the bars with the most hits, repeats them and never ends the run.
local M = require("music_run.runtime")
local Practice = require("music_run.practice")
local own = J.decode(read("assets/themes.json"))
local c = J.decode(read("assets/mr-" .. audio.cloud .. "-htdemucs-1.json"))
c.mode, c.themes = "hell", own[audio.cloud]
M.compile(c)
local plan = c.plan
assert(not Practice.part(plan, {}) and not Practice.part(plan, { { kind = "blow", time = 50 } }))
local marks = {}
for _, t in ipairs({ 30, 90, 95, 99, 150 }) do
    marks[#marks + 1] = { kind = "hit", time = plan.start + t }
end
local part = Practice.part(plan, marks)
assert(part.hits == 3 and part.from < plan.start + 90 and part.to > plan.start + 99)
assert(part.to - part.from > 9 and part.to - part.from <= 16.6, "round of " .. part.to - part.from)
local lines = {}
for _, scene in ipairs(plan.scenes) do
    for _, bar in ipairs(scene.bars) do
        lines[bar.time], lines[bar.stop] = true, true
    end
end
assert(lines[part.from] and lines[part.to], "a round does not start and end on a bar line")

local at, pitch = 0, 1
local source = {
    seek = function(_, t)
        at = t
    end,
    setVolume = function() end,
    setPitch = function(_, x)
        pitch = x
    end,
}
local arena = M.new(c, plan.start, c.duration)
arena.memory.marks = marks
local s = {
    volume = 50,
    track = { source = source, duration = c.duration },
    run = { chart = c, arena = arena, mode = "won" },
}
assert(Practice.open(s) and s.run.mode == "count" and at == part.from)
local p, hurt = s.run.practice, 0
for _ = 1, 60 * 60 do
    at = at + 1 / 60
    M.update(s.run.arena, at, 0, 0)
    Practice.follow(s)
    assert(s.run.arena.hp == 6, "practice cost a life")
    hurt = math.max(hurt, p.hurt)
end
assert(p.rounds >= 3 and at < part.to + 0.1 and hurt > 0, "standing still was safe")
assert(#s.run.arena.memory.events < #plan.events / 3)
-- Slower rounds help to learn it. Two clean ones lead back towards full speed.
Practice.pace(s, 1)
Practice.pace(s, 1)
Practice.pace(s, 1)
assert(pitch == 0.7 and p.clean == 0)
local function clean()
    at, p.hurt = part.to + 0.01, 0
    s.run.arena.time = at
    Practice.follow(s)
end
clean()
clean()
assert(pitch == 0.85 and p.clean == 0 and not p.known)
for _ = 1, 4 do
    clean()
end
assert(pitch == 1 and p.known)

-- A gamepad reaches everything the keyboard does.
local Pad = require("front.pad")
assert(Pad.key({ state = "menu" }, "a") == "return" and Pad.key({ state = "songs" }, "b") == "escape")
assert(Pad.key({ state = "run", run = { mode = "play" } }, "a") == "space")
assert(Pad.key({ state = "run", run = { mode = "play", practice = {} } }, "x") == "q")
assert(Pad.key({ state = "run", run = { mode = "lost" } }, "a") == "return")
assert(Pad.key({ state = "run", run = { mode = "won" } }, "x") == "p")

-- The map can be walked with the arrows alone, and every setting has a place of its own.
package.loaded["front.menu"], package.loaded["front.face"] = {}, {}
local Map, Settings = require("front.map"), require("front.settings")
local reached, list = { [1] = true }, { 1 }
for _, i in ipairs(list) do
    for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local j = Map.toward(i, way[1], way[2])
        if not reached[j] then
            reached[j], list[#list + 1] = true, j
        end
    end
end
assert(#list == 14, "stops out of reach: " .. 14 - #list)
for i, row in ipairs(Settings.rows) do
    assert(Settings.at(row.x + 5, row.y + 5) == i and row.y + 54 < 550, row.item[1])
end

-- The colors for color-blind eyes: danger and help lie far apart.
local Comfort = require("front.comfort")
local red, blue, yellow = Comfort.turn(345), Comfort.turn(166), Comfort.turn(41)
assert((red < 5 or red > 355) and blue > 200 and blue < 210 and yellow > 50 and yellow < 60)
Comfort.set({ flashes = false })
assert(Comfort.flash < 0.5)
Comfort.set({})
assert(Comfort.flash == 1)
print("PASS: tour, nine stars, best runs, practice, gamepad, map and colors")
