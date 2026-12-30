-- The tutorial teaches the fight as it is now. Every lesson waits for its deed, ends
-- on a bar line and never kills, and the player gets their own song back.
package.path = "./src/game/?.lua;" .. package.path
local J = require("vendor.json")
local function read(path)
    local f = io.open("src/game/" .. path, "rb")
    local bytes = f and f:read("*a")
    if f then
        f:close()
    end
    return bytes
end
local time, playing, id = 0, false, nil
local source = {
    play = function()
        playing = true
        return true
    end,
    stop = function()
        playing = false
    end,
    seek = function(_, t)
        time = t
    end,
    setVolume = function() end,
}
for _, song in ipairs(J.decode(read("assets/catalog.json"))) do
    id = song.id == "nova" and song.audioId or id
end
package.loaded["audio.tracks"] = {
    demo = function(name)
        return { id = name, audioId = id, source = source, duration = 90 }
    end,
}
love = { filesystem = { read = read } }
local Guide = require("music_run.guide")
local M = require("music_run.runtime")
local Power = require("music_run.power")
local Mind = require("music_run.mind")

--- Play for some seconds. `steer` gives a direction for the arena.
local function play(s, seconds, steer)
    for _ = 1, seconds * 40 do
        local r = s.run
        if r.mode ~= "play" then
            return
        end
        time = time + 0.025
        M.update(r.arena, time, steer(r))
        Guide.follow(s)
        assert(r.arena.hp > 0, "the tutorial killed the player")
    end
end

local own = { id = "mine", source = { stop = function() end } }
local function open()
    local s = { track = own, volume = 70, mode = "hell" }
    Guide.open(s)
    return s
end

local s = open()
assert(s.state == "run" and playing and s.mode == "hell" and s.run.chart.mode == "easy")
local beat, bars = s.run.chart.plan.beat, {}
for _, scene in ipairs(s.run.chart.plan.scenes) do
    for _, bar in ipairs(scene.bars) do
        bars[math.floor(bar.time * 100 + 0.5)] = true
    end
end
for i, l in ipairs(Guide.lessons) do
    assert(bars[l.from * 100] and bars[l.to * 100], "lesson " .. i .. " does not loop on a bar line")
    assert((l.to - l.from) % (4 * beat) < 1e-6)
end

-- Somebody who does nothing never gets past the lessons that ask for a deed.
for _, i in ipairs({ 2, 3, 4 }) do
    s = open()
    for _ = 2, i do
        Guide.key(s, "return")
    end
    assert(s.run.lesson == i)
    play(s, 60, function()
        return 0, 0
    end)
    assert(i == 2 or s.run.lesson == i, "lesson " .. i .. " passed by itself")
end

-- Somebody who does what the text says gets through.
local ways = { { 0, 0 } }
for i = 1, 8 do
    ways[i + 1] = { math.cos(i * math.pi / 4), math.sin(i * math.pi / 4) }
end
local function dodge(r, wishX, wishY, pad)
    local a, best, dx, dy = r.arena, nil, 0, 0
    for _, way in ipairs(ways) do
        local score = 60 * (way[1] * (wishX or 0) + way[2] * (wishY or 0))
        for k = 1, 12 do
            local t = a.time + 0.04 * k
            local x = math.max(72, math.min(1208, a.player.x + way[1] * 430 * 0.04 * k))
            local y = math.max(80, math.min(640, a.player.y + way[2] * 430 * 0.04 * k))
            if not wishX then
                score = score - 0.01 * (math.abs(x - 640) + math.abs(y - 360))
            end
            for _, e in ipairs(a.active) do
                local live = t >= e.time and t < e.stop
                if live and M.danger(e.kind, M.shape(a.chart, e, t, true), x, y, pad) then
                    score = score - 200 / k
                end
            end
        end
        if not best or score > best then
            best, dx, dy = score, way[1], way[2]
        end
    end
    return dx, dy
end
s = open()
local last, took, total = 1, {}, 0
while s.run.mode == "play" do
    local from = total
    while s.run.mode == "play" and s.run.lesson == last do
        play(s, 0.1, function(r)
            local text = Guide.text(r)
            assert(#text > 0 and #text < 90)
            local x, y
            local move = text:match("you go (%u+)")
            if move then
                local up = move == "LEFT" or move == "RIGHT"
                local p = r.arena.player
                x, y = up and 0 or p.x < 640 and -1 or 1, up and (p.y < 360 and -1 or 1) or 0
            end
            if last == 3 then
                -- The outer ring closes on the beat.
                local _, beat = Power.beats(r.chart.plan, r.arena.time)
                if beat and beat - r.arena.time < 0.05 and r.arena.score.flow >= 100 then
                    Guide.key(s, "space")
                end
            end
            return dodge(r, x, y, last == 2 and 6 or 12)
        end)
        total = total + 0.1
        assert(total - from < 70, "lesson " .. last .. " takes too long")
    end
    took[#took + 1] = string.format("%.0f", total - from)
    last = s.run and s.run.lesson
    if s.run.mode == "won" then
        break
    end
end
assert(#took == #Guide.lessons and not playing, "the tutorial did not end")
assert(total < 180, "the tutorial is too long")
Guide.key(s, "r")
assert(s.run.mode == "play" and s.run.lesson == 1 and playing)
Guide.key(s, "escape")
assert(s.track == own and s.state == "menu" and not s.run and not playing)
assert(Mind.new().total == 0)
print("PASS: tutorial, seconds per lesson " .. table.concat(took, " "))
