-- Measure when strikes become visible. Every one needs a call and a beat.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local function bytes(path)
    local f = assert(io.open(path))
    local d = f:read("*a")
    f:close()
    return d
end
-- Every song is checked as it was written and with every choice of the AI.
local Coach = require("music_run.coach")
local choices = { "plain", "calm", "grow", "hunt" }
local births, onBeat, called = 0, 0, 0
local frames, quiet, peak, external = 0, 0, 0, 0
local Shots = require("music_run.shots")
local Steps = require("music_run.steps")
for index = 1, #arg do
    local c = M.compile(J.decode(bytes(arg[index])), nil, arg[index])
    local a = M.new(c, c.plan.start, c.duration)
    a.coach = Coach.new({ force = choices[1 + index % 4] })
    a.immune = c.duration + 1
    if c.beatModel then
        external = external + 1
    end
    local seen = {}
    local function onGrid(t, fine)
        local beats = c.plan.beats
        for i, x in ipairs(beats) do
            local half = beats[i + 1] and (x + beats[i + 1]) / 2 or x
            if math.abs(x - t) <= 0.05 or math.abs(half - t) <= 0.05 then
                return true
            end
            -- A drum or a melody may also play the sixteenths between them.
            for q = 1, fine and beats[i + 1] and 3 or 0, 2 do
                if math.abs(x + (beats[i + 1] - x) * q / 4 - t) <= 0.05 then
                    return true
                end
            end
        end
    end
    for i = 1, math.ceil((a.finish - a.from) * 60) do
        M.update(a, a.from + i / 60, math.cos(i * 0.026), math.sin(i * 0.027))
        local active, owner = 0, nil
        for _, e in ipairs(a.active) do
            if a.time >= e.time and not e.held then
                active = active + 1
                -- Shots of the last scene may still fly, but blocks never overlap.
                if not e.shots then
                    assert(not owner or owner == e.machine, "two machines share the stage")
                    owner = e.machine
                end
                if e.scored and not seen[e] then
                    seen[e] = true
                    births = births + 1
                    called = called
                        + (e.impactTime - e.warningTime >= (e.steps and 0.749 or 0.899) and 1 or 0)
                    onBeat = onBeat
                        + (
                            (
                                    onGrid(e.impactTime, e.item.voice)
                                    or e.item.scene.style and Steps.heard(c, e.impactTime, M.value)
                                )
                                and 1
                            or 0
                        )
                end
            end
        end
        local live = 0
        for _, e in ipairs(a.active) do
            local clock = { clock = M.value(c, "flowClock", a.time) }
            for _, b in ipairs(e.time <= a.time and e.shots or {}) do
                live = live + (Shots.live(clock, b) and 1 or 0)
            end
        end
        assert(live <= 480, live)
        peak = math.max(live, peak)
        frames = frames + 1
        quiet = quiet + (active == 0 and 1 or 0)
    end
    print(index, c.plan.profile.difficulty, #c.plan.scenes, a.finish - a.from)
end
print(
    "Songs, external grids, idle frame share, peak live shots",
    #arg,
    external,
    quiet / math.max(frames, 1),
    peak
)
print("Strikes, on the beat or half beat, announced", births, onBeat, called)
assert(births > 0 and onBeat / births >= 0.95 and called == births)
