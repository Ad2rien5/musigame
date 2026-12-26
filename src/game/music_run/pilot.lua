local M = require("music_run.runtime")
-- Simulated players: reaction delay, limited foresight and repeatable mistakes.
return function(chart, bot, options)
    local game = M.new(chart, chart.selectedStart, chart.duration, false, nil, options and options.model)
    if options then
        game.trace = {}
    end
    local hits = 0
    local delay = options and options.delay
    local step = 0
    -- Forecasts of the same event at the same moment repeat from step to step.
    -- Living enemies change their mind, so they are never remembered.
    local known, rescues = setmetatable({}, { __mode = "k" }), 0
    local function forecast(e, t)
        if e.swarm or e.homing or not e.machine then
            return M.shape(chart, e, t, true)
        end
        local list, k = known[e], math.floor((t - chart.selectedStart) * 1000 + 0.5)
        if not list then
            list = {}
            known[e] = list
        end
        list[k] = list[k] or M.shape(chart, e, t, true)
        return list[k]
    end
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
            local inset = chart.features.walls and M.value(chart, "walls", game.time) or 0
            if (game.cleared or 0) ~= rescues then
                -- A rescue or a trap removes shots from the world.
                known, rescues = setmetatable({}, { __mode = "k" }), game.cleared
            end
            local frames = {}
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
                        frame[#frame + 1] = { kind = e.kind, h = forecast(e, t) }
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
                    -- A person only loses points here. A worse path is never finished.
                    if bot == "human" and score <= best then
                        break
                    end
                    local dt = j * 0.025
                    local u, v = p.x + x * 430 * dt, p.y + y * 430 * dt
                    if u < 72 + inset or u > 1208 - inset or v < 80 + inset or v > 640 - inset then
                        score = score - 10
                    end
                    u = math.max(72 + inset, math.min(1208 - inset, u))
                    v = math.max(80 + inset, math.min(640 - inset, v))
                    score = score - (math.abs(u - 640) + math.abs(v - 360)) * 0.0001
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
        if options and options.onhit and game.hp < 6 then
            -- A level test goes on to the end and only notes where it hurt.
            options.onhit(game, 6 - game.hp)
            game.hp = 6
        end
        hits = (chart.plan and require("music_run.balance").lives or 5) - game.hp
    end
    return hits, game
end
