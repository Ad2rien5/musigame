local balance = require("music_run.balance")
local Power = require("music_run.power")
-- Dancing with the song. The melody pushes every pattern one way and turns around with
-- the tune. Whoever flies the same way, beat after beat, is in step. Enough steps send a
-- wave that clears the shots nearby.
local D = {}
local rule = balance.dance

-- Which way a rising tune pushes the pattern of a scene: along the room, up, or around
-- the middle.
local along = {
    top = { 1, 0 },
    bottom = { 1, 0 },
    ends = { 1, 0 },
    left = { 0, -1 },
    right = { 0, -1 },
    sides = { 0, -1 },
    corners = { -1, 0 },
    rover = { -1, 0 },
    center = "around",
    turntable = "around",
    drumkit = { 1, 0 },
    equalizer = { 1, 0 },
    strings = { 0, -1 },
    lasers = { 1, 0 },
}

--- The current at a place, as a direction and its strength from 0 to 1. Rests have none.
function D.current(c, scene, x, y, turn)
    if not scene or scene.special or not turn then
        return 0, 0, 0
    end
    local themes = c.plan.themes
    local name = scene.theme and themes[scene.theme == "duet" and "main" or scene.theme].from or scene.machine
    local way, side = along[name], turn < 0 and -1 or 1
    if not way then
        return 0, 0, 0
    elseif way == "around" then
        local dx, dy = x - 640, y - 360
        local far = math.max(1, math.sqrt(dx * dx + dy * dy))
        return -side * dy / far, side * dx / far, math.abs(turn)
    end
    return side * way[1], side * way[2], math.abs(turn)
end

local function edge(p, dx, dy)
    local w = rule.wall
    return dx > 0.7 and p.x > 1208 - w
        or dx < -0.7 and p.x < 72 + w
        or dy > 0.7 and p.y > 640 - w
        or dy < -0.7 and p.y < 80 + w
end

--- Judge the flight from beat to beat. `shape` is the motion of the shots.
function D.observe(a, scene, value, shape)
    local d, beats, p = a.dance, a.chart.plan.beats, a.player
    if not d then
        d = { row = 0, steps = 0, beats = 0, waves = 0, next = 1 }
        while beats[d.next] and beats[d.next] < a.time do
            d.next = d.next + 1
        end
        a.dance = d
    end
    if not beats[d.next] or a.time < beats[d.next] then
        return
    end
    d.next = d.next + 1
    local x, y, when = d.x, d.y, d.time
    d.x, d.y, d.time = p.x, p.y, a.time
    if not scene or scene.special or a.frozen then
        d.x = nil
        return
    elseif not x or a.time - when > 1.6 * a.chart.plan.beat then
        return
    end
    -- The direction in the middle of the beat counts, so a turn of the tune is no trap.
    local dx, dy, force = D.current(a.chart, scene, x, y, value(a.chart, "turn", (a.time + when) / 2))
    if force < 0.6 then
        return
    end
    d.beats = d.beats + 1
    local far = (p.x - x) * dx + (p.y - y) * dy
    if far >= rule.far then
        d.row, d.steps, d.at = d.row + 1, d.steps + 1, a.time
        a.score.flow = math.min(100, a.score.flow + rule.power)
        a.score.points = a.score.points + 20 * a.score.mult
    elseif not edge(p, dx, dy) then
        -- One wrong beat does not end the dance, flying against the song does.
        d.row = math.max(0, d.row - (far < -rule.far and 3 or 1))
    end
    if d.row >= rule.steps then
        d.row, d.waves = 0, d.waves + 1
        local shots = Power.clear(a, shape, p.x, p.y, rule.reach)
        a.score.flow = math.min(100, a.score.flow + rule.wave)
        a.score.points = a.score.points + (300 + 20 * #shots) * a.score.mult
        d.wave = { time = a.time, x = p.x, y = p.y, shots = shots }
    end
end

--- The share of all beats that were danced, for the result screen.
function D.share(a)
    local d = a.dance
    return d and d.beats > 0 and d.steps / d.beats or 0
end

return D
