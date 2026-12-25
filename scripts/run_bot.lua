local M = require("music_run.runtime")
return function(chart, bot)
    local game = M.new(chart, chart.selectedStart, chart.duration)
    local hits = 0
    while game.time < game.finish and game.hp > 0 do
        local dx, dy = 0, 0
        if bot == "corner" then
            dx, dy = -1, -1
        elseif bot == "right" then
            dx = 1
        elseif bot then
            local p = game.player
            local best = -math.huge
            for i = -1, 7 do
                local x, y = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
                if i == -1 then
                    x, y = 0, 0
                end
                local score = 0
                for j = 1, 36 do
                    local dt = j * 0.025
                    local u, v = p.x + x * 430 * dt, p.y + y * 430 * dt
                    if u < 72 or u > 1208 or v < 80 or v > 640 then
                        score = score - 10
                    end
                    u, v = math.max(72, math.min(1208, u)), math.max(80, math.min(640, v))
                    score = score - (math.abs(u - 640) + math.abs(v - 360)) * 0.0001
                    for _, e in ipairs(game.active) do
                        local t = game.time + dt
                        if bot == "guided" and (e.kind == "gate" or e.kind == "flow") and t <= e.stop then
                            local cue = M.shape(chart, e, math.max(e.time, t))
                            -- Follow the visible opening instead of waiting for an imminent hit.
                            score = score - math.abs(v - cue.y) * 0.002 / j
                        end
                        if
                            t >= e.time
                            and t < e.stop
                            and M.danger(e.kind, M.shape(chart, e, t), u, v, 24)
                        then
                            score = score - 100 / j
                        end
                    end
                end
                if score > best then
                    best, dx, dy = score, x, y
                end
            end
        end
        M.update(game, game.time + 0.1, dx, dy)
        hits = 5 - game.hp
    end
    return hits, game
end
