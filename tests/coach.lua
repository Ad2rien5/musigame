-- The AI decides once per scene, gives a reason that is true, never makes Hell
-- easier, and never touches the song or closes a way.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Coach = require("music_run.coach")
local Attacks = require("music_run.attacks")
local Memory = require("music_run.memory")
local Power = require("music_run.power")
local Fair = require("scripts.fair")
local bot = require("scripts.run_bot")
local balance = require("music_run.balance")
local function bytes(path)
    local f = assert(io.open(path, "rb"))
    local b = f:read("*a")
    f:close()
    return b
end
local raw = bytes(
    "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
)
local file = io.open("src/game/assets/coach18.json", "rb")
local model = file and assert(Coach.decode(file:read("*a")))
local function level(mode)
    local c = J.decode(raw)
    c.mode = mode
    return M.compile(c)
end
local function fresh(c, options)
    local a = M.new(c, c.plan.start, c.duration)
    a.coach = Coach.new(options)
    return a
end
local function hit(a, t, source)
    a.memory.marks = a.memory.marks or {}
    table.insert(a.memory.marks, { time = t, kind = "hit", source = source })
end
local function numbers(plan)
    local list = {}
    for _, q in ipairs(plan.events) do
        list[#list + 1] =
            table.concat({ q.time, q.gap or 0, q.speed or 0, q.level or 0, tostring(q.thin) }, " ")
    end
    return table.concat(list, "\n")
end

-- A model without effects or with nonsense in them is refused.
for _, effects in ipairs({ "", ',"effects":{}', ',"effects":{"calm":0,"plain":1,"grow":1,"hunt":1}' }) do
    assert(not Coach.decode('{"version":6,"nodes":[[0,0.5]]' .. effects .. "}"))
end
assert(Coach.decode('{"version":6,"nodes":[[0,0.5]],"effects":{"calm":0.8,"plain":1,"grow":1.1,"hunt":1.2}}'))

-- The first scene that is no rest and has two others before it.
local function late(plan)
    for i = 3, #plan.scenes do
        if not plan.scenes[i].special then
            return plan.scenes[i], plan.scenes[i - 1], plan.scenes[i - 2]
        end
    end
end

for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c = level(mode)
    local plan, before = c.plan, numbers(c.plan)
    local scene, last, first = late(plan)
    -- Without a model the rules answer, with one the tree is asked.
    for _, with in ipairs(model and { false, model } or { false }) do
        local options = { model = with or nil }
        local a = fresh(c, options)
        a.time = scene.time - 0.9
        hit(a, last.time + 1, scene.machine)
        hit(a, last.time + 3, scene.machine)
        local pick = Coach.pick(a, scene)
        assert(pick == Coach.pick(a, scene), "a scene was decided twice")
        assert(pick.choice ~= "grow", "a hit player got a fuller pattern")
        assert(mode ~= "hell" or pick.choice ~= "calm", "Hell got easier")
        assert(with or mode == "hell" or pick.choice == "calm", "the rules ignored two hits")
        assert(pick.choice ~= "calm" or pick.reason:find("hit you twice"), pick.reason)
        assert((pick.choice == "plain") == (Coach.text(pick) == nil))
        -- The same past gives the same answer.
        local b = fresh(c, options)
        b.time = a.time
        hit(b, last.time + 1, scene.machine)
        hit(b, last.time + 3, scene.machine)
        assert(Coach.pick(b, scene).choice == pick.choice)

        -- Waiting in one place wakes the hunter, also when the difficulty is fixed.
        local w = fresh(c, { model = with or nil, fixed = true })
        w.time, w.coach.still[last.index] = scene.time - 0.9, last.stop - last.time
        assert(Coach.pick(w, scene).choice == (#scene.spares > 0 and "hunt" or "plain"))
        w.coach.picks, w.coach.still = {}, {}
        assert(Coach.pick(w, scene).choice == "plain", "a fixed difficulty changed")

        -- No answer comes three times in a row.
        local r = fresh(c, options)
        r.time = scene.time - 0.9
        r.coach.picks[last.index], r.coach.picks[first.index] = { choice = "grow" }, { choice = "grow" }
        if not last.special and not first.special then
            assert(Coach.pick(r, scene).choice ~= "grow")
        end
    end
    if model then
        local a = fresh(c, { model = model })
        a.time = scene.time - 0.9
        local seen = Coach.look(a, scene)
        assert(#Coach.vector(a, scene, seen) == #Coach.inputs)
        local p = Coach.chances(a, scene, seen)
        assert(
            p.calm < p.plain and p.plain < p.grow and p.plain < p.hunt,
            "a calmer scene looks more dangerous"
        )
        seen.ratio = 2
        assert(Coach.chances(a, scene, seen).plain > p.plain, "the memory of earlier runs is ignored")
    end

    -- Every choice, forced on the whole song: same moments, and always a way out.
    for _, choice in ipairs({ "calm", "grow", "hunt" }) do
        local a = fresh(c, { force = choice })
        a.player.y = 560
        local moments, spares = 0, 0
        local function make(run, q, v)
            local new = Coach.apply(run, q)
            assert(
                not new or new.time == q.time and new.warningTime == q.warningTime and new.scene == q.scene
            )
            moments = moments + 1
            return new and Attacks.make(run, new, v) or {}
        end
        if choice ~= "hunt" then
            local _, lost, room = Fair.measure(a, M, make)
            assert(moments > 10 and #lost == 0 and room > 0.7, mode .. " " .. choice .. " closed every way")
        else
            for _, s in ipairs(plan.scenes) do
                Coach.pick(a, s)
                a.time = s.stop
                Coach.extra(a, s, function(_, q)
                    spares = spares + 1
                    assert(q.shot == "aim" and q.impactTime - q.warningTime >= 0.5 - 1e-6 and q.scene == s)
                end)
                a.coach.picks[s.index].choice = "plain"
                Coach.extra(a, s, error)
            end
            assert(spares > 0)
        end
    end
    assert(numbers(plan) == before, "the plan of the song changed")
end

-- A whole run decides every scene it reached, and a checkpoint decides again but
-- remembers what happened.
do
    local c = level("normal")
    local _, a = bot(c, "human", {
        delay = 0.42,
        x = 640,
        y = 520,
        homeX = 640,
        homeY = 520,
        coach = Coach.new({ model = model or nil }),
        endless = true,
    })
    for i in ipairs(c.plan.scenes) do
        assert(a.coach.picks[i], "scene " .. i .. " was never decided")
    end
    assert(#Coach.story(a) <= 2)
    local scene = late(c.plan)
    hit(a, scene.time + 1, scene.machine)
    a.memory.checkpoints = { c.plan.start, scene.time }
    local start = Memory.retry(a.memory, scene.time + 2)
    Coach.rewind(a.coach, c.plan, start, a.memory.marks)
    Power.rewind(a.memory, start)
    assert(a.coach.picks[1] and not a.coach.picks[scene.index])
    a.time = start
    assert(Coach.look(a, scene).source >= 1, "the checkpoint forgot the hit")
end
print("PASS: one honest decision per scene, on the song and with a way out")
