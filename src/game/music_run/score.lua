local balance = require("music_run.balance")
local S = {}
function S.reset()
    return { points = 0, streak = 0, maximum = 0, mult = 1, grazes = 0, rhythm = 0, flow = 0, bonus = 0 }
end
-- Sparse songs offer fewer close passes, so each one is worth more Flow.
local gain = { 2.4, 2, 1, 0.8, 0.7 }
local function worth(star)
    return star and gain[star] or 1
end
function S.complete(s, e)
    s.points = s.points + 100 * s.mult * (s.bonus > (e.stop or 0) and 2 or 1)
    if not e.damaged then
        s.flow = math.min(100, s.flow + ((e.steps or e.show) and 0 or 5 * worth(e.item and e.item.star)))
        s.streak = s.streak + 1
        s.maximum = math.max(s.maximum, s.streak)
        s.mult = math.min(5, 1 + 0.5 * math.floor(s.streak / 5))
    end
end
function S.hit(s)
    s.mult, s.streak = 1, 0
    s.flow, s.bonus = 0.5 * s.flow, 0
end
function S.graze(a)
    local s = a.score
    local beats = a.chart.plan and a.chart.plan.beats or {}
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
    if a.chart.plan and a.chart.plan.scenes and not a.chart.classic then
        local duel = balance.duel
        if s.grazes == 1 and not a.notice then
            a.notice = { time = a.time, text = "CLOSE SHOTS GIVE POWER. IT FIRES AT THE DROP" }
        end
        s.flow = math.min(100, s.flow + (perfect and duel.beat or duel.graze) * duel.share[a.chart.mode or "normal"])
        s.points = s.points + (perfect and 60 or 25) * s.mult
        return
    end
    s.flow = math.min(100, s.flow + (perfect and 18 or 8) * worth(a.chart.plan and a.chart.plan.profile.difficulty))
    s.points = s.points + (perfect and 60 or 25) * s.mult * (s.bonus > a.time and 2 or 1)
end
--- A strike missed the player by a hair. Riskier ways score faster.
function S.close(a)
    local s = a.score
    a.close = { time = a.time, x = a.player.x, y = a.player.y }
    a.narrow = (a.narrow or 0) + 1
    s.points = s.points + 40 * s.mult
    s.flow = math.min(100, s.flow + 3 * worth(a.chart.plan and a.chart.plan.profile.difficulty))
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
        r.design and r.design.mark,
    }, "|")
end
return S
