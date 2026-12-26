local M = require("music_run.runtime")
return function(chart, bot, options)
    local game = M.new(chart, chart.selectedStart, chart.duration, false, nil, options and options.model)
    if options then
        game.trace = {}
    end
    local hits = 0
    local delay = options and options.delay
    local step = 0
    if delay then
        game.player.x, game.player.y = options.x, options.y
    end
    while game.time < game.finish and game.hp > 0 do
        local dx, dy = 0, 0
        if bot == "corner" then
            dx, dy = -1, -1
        elseif bot == "right" then
            dx = 1
        elseif bot == "circle" then
            dx, dy = math.cos(game.time * 1.7), math.sin(game.time * 1.7)
        elseif bot and bot ~= "still" then
            local p = game.player
            local best = -math.huge
            local horizon = delay and (bot == "aggressive" and 11 or 22) or bot == "aggressive" and 13 or 36
            if bot == "human" then
                -- Machines call one bar ahead, so a person plans further than 0.35 s.
                horizon = chart.plan and chart.plan.scenes and 28 or 14
            end
            local frames, gate = {}, nil
            for _, e in ipairs(bot == "human" and game.active or {}) do
                local d = e.gate
                if d and d.time > game.time and game.time >= e.warningTime + delay + 0.18 and (not gate or d.time < gate.time) then
                    gate = d
                end
            end
            for j = 1, horizon do
                local frame = {}
                local t = game.time + j * 0.025
                for _, e in ipairs(game.active) do
                    if
                        t >= e.time
                        and t < e.stop
                        and (
                            not delay
                            or game.time
                                >= (e.warningTime or e.time - 0.95) + delay + (bot == "human" and 0.18 or 0)
                        )
                    then
                        frame[#frame + 1] = { kind = e.kind, h = M.shape(chart, e, t, true) }
                    end
                end
                frames[j] = frame
            end
            for i = -1, 7 do
                local x, y = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
                if i == -1 then
                    x, y = 0, 0
                end
                local score = 0
                for j = 1, horizon do
                    local dt = j * 0.025
                    local u, v = p.x + x * 430 * dt, p.y + y * 430 * dt
                    if u < 72 or u > 1208 or v < 80 or v > 640 then
                        score = score - 10
                    end
                    u, v = math.max(72, math.min(1208, u)), math.max(80, math.min(640, v))
                    score = score - (math.abs(u - 640) + math.abs(v - 360)) * 0.0001
                    if gate then
                        -- People walk toward the opening they are shown.
                        score = score - math.sqrt((u - gate.x) ^ 2 + (v - gate.y) ^ 2) * 0.002 / j
                    end
                    for _, e in ipairs(game.active) do
                        local t = game.time + dt
                        if
                            bot == "guided"
                            and (not delay or game.time >= (e.warningTime or e.time - 0.95) + delay + (bot == "human" and 0.18 or 0))
                            and (e.kind == "gate" or e.kind == "flow")
                            and t <= e.stop
                        then
                            local cue = M.shape(chart, e, math.max(e.time, t))
                            -- Follow the visible opening instead of waiting for an imminent hit.
                            score = score - math.abs(v - cue.y) * 0.002 / j
                        end
                    end
                    for _, event in ipairs(frames[j]) do
                        local pad = bot == "grazer" and 5
                            or bot == "human" and 13
                            or bot == "aggressive" and 9
                            or bot == "cautious" and 32
                            or 24
                        if M.danger(event.kind, event.h, u, v, pad) then
                            score = score - 100 / j
                        elseif
                            (bot == "aggressive" or bot == "grazer")
                            and M.danger(event.kind, event.h, u, v, 28)
                        then
                            score = score + (bot == "grazer" and 3 or 1) / j
                        end
                    end
                end
                if score > best then
                    best, dx, dy = score, x, y
                end
            end
        end
        -- Repeatable mistakes keep paired policy comparisons on the same inputs.
        step = step + 1
        if delay and bot ~= "corner" and bot ~= "still" and bot ~= "circle" and step % 19 == 0 then
            dx, dy = -dy, dx
        end
        M.update(game, game.time + (delay or 0.1), dx, dy)
        hits = (chart.plan and require("music_run.balance").lives or 5) - game.hp
    end
    return hits, game
end
