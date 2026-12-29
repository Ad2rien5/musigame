-- The AI decides once per scene, gives a reason that is true, never makes Hell
-- easier, and never touches the song or closes a way.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Coach = require("music_run.coach")
local Attacks = require("music_run.attacks")
local Memory = require("music_run.memory")
local Power = require("music_run.power")
local Fair = require("music_run.fair")
local bot = require("music_run.pilot")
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
    assert(not Coach.decode('{"version":7,"nodes":[[0,0.5]]' .. effects .. "}"))
end
assert(Coach.decode('{"version":7,"nodes":[[0,0.5]],"effects":{"calm":0.8,"plain":1,"grow":1.1,"hunt":1.2}}'))

-- The first scene that is no rest and has two others before it.
local function late(plan)
    for i = 3, #plan.scenes do
        if Coach.turn(plan.scenes[i]) then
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
        a.time = Coach.turn(scene) - 0.95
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
        w.time = Coach.turn(scene) - 0.95
        w.coach.spot = { x = 640, y = 360, time = w.time - balance.coach.wait - 1 }
        assert(Coach.pick(w, scene).choice == (#scene.spares > 0 and "hunt" or "plain"))
        w.coach.picks, w.coach.spot = {}, nil
        assert(Coach.pick(w, scene).choice == "plain", "a fixed difficulty changed")

        -- No answer comes three times in a row.
        local r = fresh(c, options)
        r.time = Coach.turn(scene) - 0.95
        r.coach.picks[last.index], r.coach.picks[first.index] = { choice = "grow" }, { choice = "grow" }
        if not last.special and not first.special then
            assert(Coach.pick(r, scene).choice ~= "grow")
        end
    end
    if model then
        local a = fresh(c, { model = model })
        a.time = Coach.turn(scene) - 0.95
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
            local turn = Coach.turn(q.scene)
            assert(turn and q.time >= turn - 0.06 or new == q, "the first part of a scene changed")
            moments = moments + 1
            return new and Attacks.make(run, new, v) or {}
        end
        if choice ~= "hunt" then
            local _, lost, room = Fair.measure(a, M, make)
            assert(moments > 10 and #lost == 0 and room > 0.7, mode .. " " .. choice .. " closed every way")
        else
            for _, s in ipairs(plan.scenes) do
                local pick, before = Coach.pick(a, s), nil
                pick.time, a.time = s.time, s.stop
                -- Somebody who waits for the whole scene.
                a.coach.spot = { x = 300, y = 560, time = s.time }
                a.player.x, a.player.y = 300, 560
                local n = 0
                Coach.extra(a, s, function(_, q)
                    spares, n = spares + 1, n + 1
                    assert(
                        q.shot == "trap"
                            and math.abs(q.time - q.warningTime - balance.coach.trap.warn) < 1e-6
                            and q.scene == s
                    )
                    assert(not before or q.time - before >= 1.8 - 1e-6, "two traps at once")
                    before = q.time
                    -- It stays where the player was. Leaving it takes less than half a second.
                    local e = Attacks.make(a, q, M.value)[1]
                    a.player.x = 1000
                    local h = M.shape(c, e, q.time + 0.01)
                    assert(M.danger(e.kind, h, 300, 560, 11) and not M.danger(e.kind, h, 1000, 560, 11))
                    assert(not M.danger(e.kind, h, 300 + 0.5 * 430, 560, 11), "too large to leave")
                    a.player.x = 300
                end)
                assert(n <= balance.coach.hunt.traps)
                -- Who moved on after the first trap is left alone.
                if n > 1 then
                    pick.next, pick.traps, pick.trap = nil, nil, nil
                    local again = 0
                    a.coach.spot.time = a.time
                    Coach.extra(a, s, function()
                        again = again + 1
                    end)
                    assert(again == 1, "the hunter followed somebody who left")
                end
                pick.choice = "plain"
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
        local turn = Coach.turn(c.plan.scenes[i])
        assert((a.coach.picks[i] ~= nil) == (turn ~= nil), "scene " .. i .. " was not decided once")
        assert(not turn or math.abs(a.coach.picks[i].time - turn + 0.95) < 0.02, "a late decision")
    end
    assert(#Coach.story(a) <= 2)
    local scene = late(c.plan)
    hit(a, scene.time + 1, scene.machine)
    local first = Coach.turn(c.plan.scenes[1]) and 1 or 2
    a.memory.checkpoints = { c.plan.start, scene.time }
    local start = Memory.retry(a.memory, scene.time + 2)
    Coach.rewind(a.coach, c.plan, start, a.memory.marks)
    Power.rewind(a.memory, start)
    assert(a.coach.picks[first] and not a.coach.picks[scene.index])
    a.time = start
    assert(Coach.look(a, scene).source >= 1, "the checkpoint forgot the hit")
end
print("PASS: one honest decision per scene, on the song and with a way out")
