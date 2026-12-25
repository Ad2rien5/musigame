package.path = "./src/game/?.lua;" .. package.path
local Arena = require("arena")
local Events = require("audio.events")
local held = {}
love = love or {}
local input = { keyboard = {
    isDown = function(k)
        return held[k]
    end,
} }
love.keyboard = input.keyboard
local function steer(a, kind, n)
    local p = a.player
    local x, y = 0, 0
    if kind == "circle" then
        x, y = math.cos(n * 0.22), math.sin(n * 0.22)
    elseif kind == "edge" then
        x = math.sin(n * 0.1)
    elseif kind == "random" then
        x, y = math.sin(n * 78.23), math.cos(n * 42.77)
    elseif kind == "dodge" or kind == "rhythm" then
        local best = -math.huge
        for i = 0, 7 do
            local dx, dy = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
            local u, v = p.x + dx * 125, p.y + dy * 125
            local score = math.min(200, u, 1600 - u, v, 900 - v)
            for _, g in ipairs(a.groups) do
                for _, e in ipairs(g.manager.enemys) do
                    local d = math.sqrt((u - e.x - (e.vx or 0) * 0.2) ^ 2 + (v - e.y - (e.vy or 0) * 0.2) ^ 2)
                    score = score - math.max(0, 170 - d) * 3
                end
            end
            if a.zone then
                score = score - math.max(0, 240 - math.sqrt((u - a.zone.x) ^ 2 + (v - a.zone.y) ^ 2)) * 5
            end
            if score > best then
                best, x, y = score, dx, dy
            end
        end
        if kind == "rhythm" and a.beat.eta < 0.1 then
            a:dash(a.time)
        end
    end
    held = { left = x < -0.4, right = x > 0.4, up = y < -0.4, down = y > 0.4 }
end
local function run(chart, kind, x, y, seconds)
    local a = Arena.new(chart, "Normal", true, true)
    a.simple = true
    a.player.x, a.player.y = x or 800, y or 450
    for i = 1, math.floor(seconds * 10) do
        steer(a, kind, i)
        a:update(i / 10)
        if a.player.life <= 0 then
            break
        end
    end
    return a
end
if ... == "tests.bots" then
    return run
end
local function check(chart, name)
    local counts = {}
    for _, x in ipairs({ 12, 1588 }) do
        for _, y in ipairs({ 12, 888 }) do
            local a = run(chart, "corner", x, y, 60)
            counts[#counts + 1] = #a.hits
            if chart.survival then
                assert(#a.hits > 0 and a.hits[1] < 6.1)
            end
        end
    end
    print(name, table.concat(counts, ","))
end
do
    local beats = {}
    for i = 1, 120 do
        beats[i] = i * 0.5
    end
    local c = {
        list = {
            {
                time = 1,
                type = "straight",
                pattern = "rain",
                intensity = 0.6,
                parameters = {
                    speed = 170,
                    bullet_count = 10,
                },
            },
        },
        beats = beats,
        bpm = 120,
        duration = 60,
        sync = true,
        survival = true,
        director = true,
    }
    check(c, "120 BPM")
    for _, kind in ipairs({ "stationary", "edge", "circle", "random", "dodge", "rhythm" }) do
        local a = run(c, kind, 800, kind == "edge" and 12 or 450, 60)
        print(kind, a.time, #a.hits)
    end
end
