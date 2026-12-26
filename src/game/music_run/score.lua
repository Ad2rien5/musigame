local S = {}
function S.reset()
    return { points = 0, streak = 0, maximum = 0, mult = 1, grazes = 0 }
end
function S.complete(s, e)
    s.points = s.points + 100 * s.mult
    if not e.damaged then
        s.streak = s.streak + 1
        s.maximum = math.max(s.maximum, s.streak)
        s.mult = math.min(5, 1 + 0.5 * math.floor(s.streak / 5))
    end
end
function S.hit(s)
    s.mult, s.streak = 1, 0
end
function S.copy(s)
    local copy = {}
    for k, v in pairs(s) do
        copy[k] = v
    end
    return copy
end
function S.key(track, r)
    return table.concat({
        "run14",
        track.audioId,
        r.chart.version or (r.chart.basic and "basic" or "stems"),
        r.full and "full" or "quick",
        math.floor(r.start * 1000 + 0.5),
    }, "|")
end
return S
