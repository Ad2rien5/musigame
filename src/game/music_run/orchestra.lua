local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Signature = require("music_run.signature")
local Groove = require("music_run.groove")
local balance = require("music_run.balance")
local Voices = require("music_run.voices")
local Show = require("music_run.show")
local Tempo = require("music_run.tempo")
-- Turns a song into scenes. One machine owns the stage at a time. Here the song is
-- cut into bars and scenes, and the show decides what each of them plays.
local O = {}

local function bars(c, plan)
    local down, d, list = c.downbeats or {}, 1, {}
    for _, t in ipairs(plan.beats) do
        if t >= plan.start and t < plan.finish then
            while down[d] and down[d] < t - 0.055 do
                d = d + 1
            end
            local bar = list[#list]
            local marked = down[d] and math.abs(down[d] - t) < 0.055
            local split = not bar
                or marked and #bar.beats >= 3
                or #bar.beats >= (#down > 0 and 6 or 4)
                or t - bar.beats[#bar.beats] > 2
            if split then
                if bar then
                    bar.stop = t
                end
                bar = { time = t, beats = {} }
                list[#list + 1] = bar
            end
            bar.beats[#bar.beats + 1] = t
        end
    end
    if #list > 0 then
        list[#list].stop = plan.finish
    end
    return list
end

local function stage(plan, list, least, most)
    local scenes, first = {}, 1
    local function part(t)
        for i = #plan.parts, 1, -1 do
            if t >= plan.parts[i].time - 0.3 then
                return plan.parts[i], i
            end
        end
        return plan.parts[1], 1
    end
    for i = 2, #list + 1 do
        local start = list[first].time
        local now = list[i] and list[i].time or plan.finish
        local _, before = part(list[i - 1].time)
        local _, after = part(now)
        local left = plan.finish - now
        local cut = now - start >= least and after ~= before or now - start >= most
        if not list[i] or cut and left >= math.min(10, least - 1) then
            local scene = { index = #scenes + 1, time = start, stop = now, bars = {} }
            for j = first, i - 1 do
                scene.bars[#scene.bars + 1] = list[j]
            end
            scene.phase = part((start + now) / 2)
            -- The last bar belongs to the player.
            local rest = scene.bars[#scene.bars]
            scene.rest = rest.time
            scene.clear = math.min(now, rest.time + 0.4 * (rest.stop - rest.time))
            scenes[#scenes + 1] = scene
            first = i
        end
    end
    return scenes
end

--- Before the song opens up everything hangs in the air for one beat and does no
-- harm. On the first beat of the hot scene it all takes off together.
local function hang(c, plan, scenes)
    plan.hangs = {}
    local still, clock = c.features.hush, c.features.flowClock
    for i = 2, #scenes do
        local s, before = scenes[i], scenes[i - 1]
        if s.style and before.style and s.style.name == "chorus" and before.style.name ~= "chorus" then
            local beats = before.bars[#before.bars].beats
            local from = math.max(beats[#beats], s.time - 0.8)
            if s.time - from > 0.2 then
                plan.hangs[#plan.hangs + 1] = { from = from, to = s.time }
                for k = 1 + math.ceil(from * c.fps), math.floor(s.time * c.fps) do
                    still[k] = 1
                end
            end
        end
    end
    -- The world stops for good here. It never has to catch up.
    local last, now = clock[1], clock[1]
    for k = 2, #clock do
        local gain = clock[k] - last
        last = clock[k]
        now = now + (still[k] > 0 and 0 or gain)
        clock[k] = now
    end
end

--- Mark the places where the song clearly opens up. The player strikes back there.
local function drops(plan, scenes)
    local last
    for i = 2, #scenes do
        local s, before = scenes[i], scenes[i - 1]
        local opens = s.style.name == "chorus" and before.style.name ~= "chorus"
            or s.heat - before.heat > 0.15
        local far = s.time - (last or plan.start - 10)
        if far > 18 and (opens or far > 30 and s.style.name == "chorus") then
            s.blast, last = true, s.time
        end
    end
    if not last and plan.climax.index > 1 then
        plan.climax.blast = true
    end
end

function O.compose(c, plan, v)
    local list = bars(c, plan)
    if #list == 0 then
        plan.scenes = {}
        return {}
    end
    Tempo.read(c, plan)
    local star, scenes = plan.profile.difficulty, stage(plan, list, 8, 12)
    local climax
    for _, scene in ipairs(scenes) do
        local sum, n = 0, 0
        for _, bar in ipairs(scene.bars) do
            bar.heat = v(c, "heat", (bar.time + bar.stop) / 2)
            sum, n = sum + bar.heat, n + 1
        end
        scene.heat, scene.star = sum / n, star
        climax = (not climax or scene.heat > climax.heat) and scene or climax
    end
    plan.scenes, plan.climax = scenes, climax
    plan.cast = Machines.cast(plan.profile)
    plan.signature = Signature.read(c, plan.profile, list, climax.bars, v)
    for i, scene in ipairs(scenes) do
        scene.groove = Groove.read(c, scene.bars, v)
        scene.style = Voices.style(scenes, i, climax)
        scene.clear = scene.stop - 0.2
    end
    hang(c, plan, scenes)
    drops(plan, scenes)
    Show.cast(c, plan, v)
    Show.arrange(plan)
    Show.acts(plan)
    for i, scene in ipairs(scenes) do
        -- Shots outlive their scene, so patterns flow into each other. Only
        -- a quiet scene wants an empty room.
        local after = scenes[i + 1]
        scene.leave = after and not after.special and after.stop
            or after and after.blast and scene.stop + 0.1
            or scene.stop
    end
    plan.route = Route.compose(c, scenes, star, v, balance.show[c.mode or "normal"].drift)
    local events = Show.compose(c, plan, v)
    -- The machine can only fall apart on the last beat of the last hot scene, so
    -- an early climax never empties the rest of the song.
    local last = climax
    for i = climax.index + 1, #scenes do
        if scenes[i].heat >= 0.85 * climax.heat and not scenes[i].special then
            last = scenes[i]
        end
    end
    plan.last, plan.finale = last, last.clear - 0.05
    for _, t in ipairs(plan.beats) do
        if t > last.time and t <= last.clear then
            plan.finale = t
        end
    end
    -- The player strikes back whenever the song opens up, and once more at the
    -- end. More than half of that power breaks the machine.
    plan.blasts = {}
    for _, scene in ipairs(scenes) do
        plan.blasts[#plan.blasts + 1] = scene.blast and scene.time or nil
    end
    plan.toughness = balance.duel.toughness * (#plan.blasts + 1)
    return events
end

function O.scene(plan, t)
    for _, s in ipairs(plan.scenes or {}) do
        if t < s.stop then
            return s
        end
    end
end

return O
