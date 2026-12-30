local balance = require("music_run.balance")
local S = {}
function S.reset()
    return { points = 0, streak = 0, maximum = 0, mult = 1, grazes = 0, rhythm = 0, flow = 0 }
end
--- A big strike that was survived.
function S.complete(s, e)
    s.points = s.points + 100 * s.mult
    if not e.damaged then
        s.flow = math.min(100, s.flow + ((e.steps or e.show) and 0 or 5))
        s.streak = s.streak + 1
        s.maximum = math.max(s.maximum, s.streak)
        s.mult = math.min(5, 1 + 0.5 * math.floor(s.streak / 5))
    end
end
function S.hit(s)
    s.mult, s.streak = 1, 0
end
--- A shot passed close by, or the rim of a gate for its own `gain`. On the beat it is
-- worth more.
function S.graze(a, gain)
    local s, duel = a.score, balance.duel
    local beats = a.chart.plan.beats
    local j = a.grazeBeat or 1
    while beats[j] and beats[j] < a.time - 0.1 do
        j = j + 1
    end
    a.grazeBeat = j
    local perfect = beats[j] and math.abs(beats[j] - a.time) <= 0.1
    if perfect then
        s.rhythm = s.rhythm + 1
        a.perfect = a.time
    end
    if s.grazes == 1 and not a.notice then
        a.notice = {
            time = a.time,
            title = "CLOSE",
            text = "Skimming a bullet is a small bonus. The music fills your ring anyway",
        }
    end
    s.flow = math.min(100, s.flow + (gain or perfect and duel.beat or duel.graze))
    s.points = s.points + (perfect and 60 or 25) * s.mult
end
-- The three stars of a song, in every mode: finish it, break the machine, take at most
-- this many hits. Each one is kept once it was earned.
S.goals, S.few = { "done", "broke", "clean" }, 2
function S.stars(a, won)
    return {
        done = won,
        broke = won and a.broken ~= nil,
        clean = won and a.memory.hits <= S.few,
    }
end
--- What was earned so far. Songs that were finished before there were stars keep that one.
function S.earned(ranks, mode, id)
    local kept = ranks["stars18:" .. (mode or "normal") .. ":" .. id]
    if type(kept) == "table" then
        return kept
    end
    return type(ranks[S.clear(mode, id)]) == "table" and { done = true } or nil
end
--- Add the stars of a run. Returns all of them and whether one is new.
function S.earn(ranks, mode, id, stars)
    local all, fresh = {}, false
    local old = S.earned(ranks, mode, id) or {}
    for _, goal in ipairs(S.goals) do
        all[goal] = old[goal] == true or stars[goal] or false
        fresh = fresh or all[goal] and not old[goal]
    end
    if all.done then
        ranks["stars18:" .. (mode or "normal") .. ":" .. id] = all
    end
    return all, fresh
end
--- What the next star asks for.
function S.next(a, all)
    local n, need = require("music_run.power").cracks(a)
    local mode, count = a.chart.mode or "normal", 0
    for _, goal in ipairs(S.goals) do
        count = count + (all[goal] and 1 or 0)
    end
    if mode == "easy" and count == 2 then
        return "Two stars on Relaxed. You are ready for Normal"
    elseif not all.done then
        return "Next star: hold on until the song ends"
    elseif not all.broke then
        return string.format(
            "Next star: break the machine. You did %d%% of it, and Space on the beat hits twice as hard",
            math.floor(100 * math.min(1, n / need))
        )
    elseif not all.clean then
        return string.format("Next star: take at most %d hits. This time it was %d", S.few, a.memory.hits)
    end
    return mode == "hell" and "All three stars on Hell. Nothing is left to prove"
        or "All three stars. " .. (mode == "easy" and "Normal" or "Hell") .. " has three more"
end
function S.copy(s)
    local copy = {}
    for k, v in pairs(s) do
        copy[k] = v
    end
    return copy
end
--- Where songs finished before the stars are kept, per mode. Nothing is removed there.
function S.clear(mode, id)
    return "clear18:" .. (mode or "normal") .. ":" .. id
end
function S.key(track, r)
    return table.concat({
        "run18",
        r.chart.mode or "normal",
        track.audioId,
        r.chart.version or (r.chart.basic and "basic" or "stems"),
        r.full and "full" or r.chart.plan and r.chart.plan.bossStage and "boss" or "level",
        math.floor(r.start * 1000 + 0.5),
    }, "|")
end
return S
