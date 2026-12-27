local M = require("music_run.runtime")
local Orchestra = require("music_run.orchestra")
local Route = require("music_run.route")
-- Simulated players: reaction delay, limited foresight and repeatable mistakes.
return function(chart, bot, options)
    local game = M.new(chart, chart.selectedStart, chart.duration, false, nil, options and options.model)
    if options then
        game.trace = {}
    end
    local hits = 0
    -- Where this player likes to be when nothing threatens them.
    local homeX, homeY = options and options.homeX or 640, options and options.homeY or 360
    local delay = options and options.delay
    local step = 0
    -- Forecasts of the same event at the same moment repeat from step to step.
    -- Living enemies change their mind, so they are never remembered.
    local known, rescues = setmetatable({}, { __mode = "k" }), 0
    local function forecast(e, t)
        if e.swarm or e.homing or e.muzzle or not e.machine then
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
    -- A person looks at the whole picture. All shots of one moment share a map,
    -- so a dense chorus costs about as much as a quiet verse.
    local maps, floor = {}, math.floor
    local reach = 13
    local function map(e, t)
        local k = floor((t - chart.selectedStart) * 1000 + 0.5)
        local m = maps[k]
        if not m then
            m = { seen = {}, cells = {} }
            maps[k] = m
        end
        if not m.seen[e] then
            m.seen[e] = true
            local h, cells = M.shape(chart, e, t, true), m.cells
            local d, clock, r = h.distance, h.clock, (h.core or 7) + reach
            for _, b in ipairs(h.shots) do
                if not b.out or clock < b.out and clock >= (b.from or 0) then
                    local x, y = b.x + b.dx * d, b.y + b.dy * d
                    for row = floor((y - r) / 48), floor((y + r) / 48) do
                        for col = floor((x - r) / 48), floor((x + r) / 48) do
                            local at = row * 64 + col
                            local cell = cells[at]
                            if not cell then
                                cell = {}
                                cells[at] = cell
                            end
                            local n = #cell
                            cell[n + 1], cell[n + 2], cell[n + 3] = x, y, r * r
                        end
                    end
                end
            end
        end
        return m.cells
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
        elseif bot == "updown" then
            dy = math.sin(3 * game.time) > 0 and 1 or -1
        elseif bot == "sideways" then
            dx = math.sin(3 * game.time) > 0 and 1 or -1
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
                known, rescues, maps = setmetatable({}, { __mode = "k" }), game.cleared, {}
            end
            local wantX, wantY, pull = homeX, homeY, 0.0001
            local scene = bot == "human" and chart.plan and chart.plan.scenes and Orchestra.scene(chart.plan, game.time)
            if scene and scene.special == "spot" then
                -- The light is always visible, so a person walks with it.
                wantX, wantY = Route.at(chart.plan.route, game.time)
                pull = 0.01
            elseif scene and scene.special == "rush" then
                -- So is the next gate, from the moment it takes off.
                local near
                for _, e in ipairs(game.active) do
                    if e.gate and game.time >= e.time + delay then
                        local x = M.shape(chart, e, game.time).x
                        if x > p.x - 40 and (not near or x < near) then
                            near, wantX, wantY, pull = x, 420, (e.gate.top + e.gate.low) / 2, 0.01
                        end
                    end
                end
            end
            local frames = {}
            for k in pairs(maps) do
                if k < (game.time - chart.selectedStart) * 1000 - 1 then
                    maps[k] = nil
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
                        if bot == "human" and e.machine and e.shots and not e.homing and not e.swarm and not e.muzzle then
                            frame.cells = map(e, t)
                        else
                            frame[#frame + 1] = { kind = e.kind, h = forecast(e, t) }
                        end
                    end
                end
                frames[j] = frame
            end
            for i = -1, bot == "human" and 15 or 7 do
                -- The second round holds Shift.
                local slow = i > 7 and 0.5 or 1
                local x, y = slow * math.cos(i * math.pi / 4), slow * math.sin(i * math.pi / 4)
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
                    score = score - (math.abs(u - wantX) + math.abs(v - wantY)) * pull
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
                    local cell = frames[j].cells and frames[j].cells[floor(v / 48) * 64 + floor(u / 48)]
                    for n = 1, cell and #cell or 0, 3 do
                        local far, down = u - cell[n], v - cell[n + 1]
                        if far * far + down * down < cell[n + 2] then
                            score = score - 100 / j
                            break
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
        -- A person who slips keeps going the wrong way until they notice.
        local slip = bot == "human" and math.floor(delay / 0.1 + 0.5) or 1
        if delay and bot ~= "corner" and bot ~= "still" and bot ~= "circle" and step % 19 < slip then
            dx, dy = -dy, dx
        end
        -- Reaction is late, but the hand still corrects itself several times a second.
        M.update(game, game.time + (bot == "human" and math.min(0.1, delay) or delay or 0.1), dx, dy)
        if options and options.onhit and game.hp < 6 then
            -- A level test goes on to the end and only notes where it hurt.
            options.onhit(game, 6 - game.hp)
            game.hp = 6
        end
        hits = (chart.plan and require("music_run.balance").lives or 5) - game.hp
    end
    return hits, game
end
