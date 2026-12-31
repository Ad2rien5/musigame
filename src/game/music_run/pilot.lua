local M = require("music_run.runtime")
local Power = require("music_run.power")
local Orchestra = require("music_run.orchestra")
local Route = require("music_run.route")
local Chamber = require("music_run.chamber")
-- Simulated players: reaction delay, limited foresight and repeatable mistakes.
return function(chart, bot, options)
    local game = M.new(chart, chart.selectedStart, chart.duration)
    if options then
        game.coach = options.coach
    end
    local hits = 0
    -- Where this player likes to be when nothing threatens them.
    local homeX, homeY = options and options.homeX or 640, options and options.homeY or 360
    local delay = options and options.delay
    local step = 0
    -- Forecasts of the same event at the same moment repeat from step to step.
    local known, rescues = setmetatable({}, { __mode = "k" }), 0
    local function forecast(e, t)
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
    -- People strike a moment after the ring is full, near a beat but never exactly on it,
    -- and keep it when a drop is close. The slips repeat, so runs can be compared.
    local slips, press, strikes = { 0.03, -0.07, 0.1, 0, -0.14, 0.06, 0.17, -0.04 }, nil, 0
    local function strike(to, dx, dy)
        if bot ~= "human" or options and options.strike == false then
            return
        end
        if game.score.flow < 100 then
            press = nil
            return
        end
        if not press then
            local _, beat = Power.beats(chart.plan, game.time + 0.4)
            press = beat and beat + slips[strikes % #slips + 1] * (options and options.rhythm or 1)
            for _, at in ipairs(chart.plan.blasts) do
                if press and at > game.time and at - press < 4 then
                    press = nil
                end
            end
        end
        if press and press <= to then
            M.update(game, math.max(game.time, press), dx, dy)
            strikes = strikes + (M.strike(game) and 1 or 0)
            press = nil
        end
    end
    if delay then
        game.player.x, game.player.y = options.x, options.y
    end
    -- A newcomer looks less far ahead and often stays on a way too long.
    local clumsy = options and options.clumsy
    local heldX, heldY = 0, 0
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
            local horizon = delay and 22 or 36
            if bot == "human" then
                -- Machines call one bar ahead, so a person plans further than 0.35 s.
                horizon = clumsy and 17 or 28
            end
            if (game.cleared or 0) ~= rescues then
                -- A rescue or a blow removes shots from the world.
                known, rescues, maps = setmetatable({}, { __mode = "k" }), game.cleared, {}
            end
            local wantX, wantY, pull = homeX, homeY, 0.0001
            local scene = bot == "human" and Orchestra.scene(chart.plan, game.time)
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
                local t = game.time + j * 0.025
                local frame = { room = { Chamber.at(chart.plan, t) } }
                for _, e in ipairs(game.active) do
                    if
                        (t >= e.time or clumsy and e.kind == "trap")
                        and t < e.stop
                        and (
                            not delay
                            or game.time
                                >= (e.ring or e.warningTime or e.time - 0.95) + delay + (bot == "human" and 0.18 or 0)
                        )
                    then
                        if bot == "human" and e.shots then
                            frame.cells = map(e, t)
                        elseif e.kind == "trap" and clumsy then
                            -- Everybody leaves a marked place, however late they are.
                            frame[#frame + 1] = { kind = e.kind, h = forecast(e, math.max(t, e.time)) }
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
                    local room = frames[j].room
                    local inU, inV = Chamber.hold(room[1], room[2], room[3], u, v, 8)
                    if math.abs(inU - u) + math.abs(inV - v) > 0.001 then
                        score = score - 10
                    end
                    u, v = inU, inV
                    score = score - (math.abs(u - wantX) + math.abs(v - wantY)) * pull
                    local cell = frames[j].cells and frames[j].cells[floor(v / 48) * 64 + floor(u / 48)]
                    for n = 1, cell and #cell or 0, 3 do
                        local far, down = u - cell[n], v - cell[n + 1]
                        if far * far + down * down < cell[n + 2] then
                            score = score - 100 / j
                            break
                        end
                    end
                    for _, event in ipairs(frames[j]) do
                        local pad = bot == "grazer" and 5 or bot == "human" and 13 or 24
                        if M.danger(event.kind, event.h, u, v, pad) then
                            score = score - 100 / j
                        elseif bot == "grazer" and M.danger(event.kind, event.h, u, v, 28) then
                            score = score + 3 / j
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
        if clumsy and step % 4 ~= 1 then
            dx, dy = heldX, heldY
        end
        heldX, heldY = dx, dy
        -- Reaction is late, but the hand still corrects itself several times a second.
        local to = game.time + (bot == "human" and math.min(0.1, delay) or delay or 0.1)
        strike(to, dx, dy)
        M.update(game, to, dx, dy)
        if options and options.onhit and game.hp < 6 then
            -- A level test goes on to the end and only notes where it hurt.
            options.onhit(game, 6 - game.hp)
            game.hp = 6
        end
        if options and options.endless and game.hp <= 0 then
            -- Training wants the end of the song too.
            game.hp = require("music_run.balance").lives
        end
        hits = require("music_run.balance").lives - game.hp
    end
    return hits, game
end
