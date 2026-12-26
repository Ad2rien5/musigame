-- A short silent rehearsal uses the live collision and warning code.
local Runtime = require("music_run.runtime")
local Guide = {}
function Guide.open(s)
    local f = { energy = {}, pitch = {}, bass = {}, kick = {}, snare = {}, timbre = {} }
    for i = 1, 626 do
        f.energy[i], f.pitch[i], f.bass[i], f.kick[i], f.snare[i], f.timbre[i] =
            0.6, 0.5, 0.5, i % 12 == 1 and 1 or 0, 1, 0.4
    end
    local c = Runtime.prepare({
        basic = true,
        lesson = true,
        barrage = true,
        beats = { 1.5, 4, 7, 10, 13, 16, 19, 22 },
        features = f,
        duration = 25,
        fps = 25,
        bpm = 125,
        confidence = 1,
        gameplayEvents = {
            { time = 2, kind = "gate", phrase = 0 },
            { time = 6, kind = "gate", phrase = 1 },
            { time = 10, kind = "gate", phrase = 2 },
            { time = 13, kind = "gate", phrase = 3 },
        },
    })
    local a = Runtime.new(c, 0, 25)
    a.noAI = true
    s.state = "run"
    s.run = { mode = "play", chart = c, arena = a, start = 0, guide = true, best = 0 }
end

function Guide.key(s, key)
    if key == "escape" then
        s.run = nil
        s.state = "menu"
    elseif key == "r" then
        Guide.open(s)
    elseif key == "return" then
        if s.run.mode == "paused" then
            s.run.mode = "play"
        else
            require("music_run.controller").open(s)
        end
    end
end
return Guide
