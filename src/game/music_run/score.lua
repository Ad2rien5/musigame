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
    s.mult, s.streak, s.flow = 1, 0, 0.5 * s.flow
end
--- A shot passed close by. On the beat it is worth more.
function S.graze(a)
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
            text = "Close shots fill your ring. When it is full, it strikes back",
        }
    end
    s.flow = math.min(100, s.flow + (perfect and duel.beat or duel.graze) * duel.share[a.chart.mode or "normal"])
    s.points = s.points + (perfect and 60 or 25) * s.mult
end
function S.rank(a)
    local m = a.memory
    local quality = 0.55 * m.clean / math.max(1, #m.parts)
        + 0.35 * math.max(0, 1 - m.hits / balance.lives)
        + 0.1 * math.min(1, a.score.rhythm / 8)
        - 0.1 * m.retries
    if quality >= 0.9 then
        return "S", 3
    end
    if quality >= 0.72 then
        return "A", 3
    end
    if quality >= 0.46 then
        return "B", 2
    end
    return "C", 1
end
function S.copy(s)
    local copy = {}
    for k, v in pairs(s) do
        copy[k] = v
    end
    return copy
end
--- Every mode keeps its own ranks. Older ones stay in the file untouched.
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
