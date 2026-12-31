local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Signature = require("music_run.signature")
local Groove = require("music_run.groove")
local balance = require("music_run.balance")
local Voices = require("music_run.voices")
local Show = require("music_run.show")
local Tempo = require("music_run.tempo")
local Chamber = require("music_run.chamber")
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

--- Before the song opens up everything slows down for one beat and does no harm. On the
-- first beat of the hot scene it all takes off together. It never stops completely, because
-- a picture that stands still looks like a game that hangs.
local function hang(c, plan, scenes)
    plan.hangs = {}
    local pace = {}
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
                    pace[k] = math.max(0.16, 1 - 4 * (k / c.fps - from) / (s.time - from))
                end
            end
        end
    end
    -- What is lost here is lost for good. The world never has to catch up.
    local last, now = clock[1], clock[1]
    for k = 2, #clock do
        local gain = clock[k] - last
        last = clock[k]
        now = now + gain * (pace[k] or still[k] > 0 and 0 or 1)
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

--- Heat, style and the hottest scene of a list.
local function read(c, plan, scenes, v)
    local climax
    for i, scene in ipairs(scenes) do
        local sum, n = 0, 0
        for _, bar in ipairs(scene.bars) do
            bar.heat = v(c, "heat", (bar.time + bar.stop) / 2)
            sum, n = sum + bar.heat, n + 1
        end
        scene.index, scene.heat, scene.star = i, sum / n, plan.profile.difficulty
        if not scene.special then
            climax = (not climax or scene.heat > climax.heat) and scene or climax
        end
    end
    plan.scenes, plan.climax = scenes, climax or scenes[1]
    for i, scene in ipairs(scenes) do
        scene.style, scene.blast = Voices.style(scenes, i, plan.climax), nil
    end
    drops(plan, scenes)
end

--- An attack needs time to be understood, to grow and to end. So pieces of the song that
-- belong together become one long scene. A new one only begins where the music really
-- changes: at a chorus, at its end, at a rest, or when a scene gets too long.
local function join(plan, cells)
    local rule, out = balance.scene, {}
    local function long(s)
        return s.stop - s.time
    end
    local function take(into, s)
        for _, bar in ipairs(s.bars) do
            into.bars[#into.bars + 1] = bar
        end
        into.stop, into.rest = s.stop, s.rest
    end
    for _, s in ipairs(cells) do
        local last = out[#out]
        local loud = s.style.name == "chorus"
        local new = not last
            or s.special
            or last.special
            or (s.blast or loud ~= last.loud) and long(last) >= rule.least
            or long(last) + long(s) > rule.most
        if new then
            s.loud = loud
            out[#out + 1] = s
        else
            take(last, s)
        end
    end
    -- What is left over is too short to say anything, so it goes to a neighbour.
    local i = 1
    while out[i] do
        local s, before, after = out[i], out[i - 1], out[i + 1]
        if s.special or long(s) >= rule.least then
            i = i + 1
        elseif before and not before.special and long(before) + long(s) <= rule.stretch then
            take(before, table.remove(out, i))
        elseif after and not after.special and long(after) + long(s) <= rule.stretch then
            take(s, table.remove(out, i + 1))
        else
            i = i + 1
        end
    end
    for _, s in ipairs(out) do
        for k = #plan.parts, 1, -1 do
            if (s.time + s.stop) / 2 >= plan.parts[k].time - 0.3 then
                s.phase = plan.parts[k]
                break
            end
        end
    end
    return out
end

function O.compose(c, plan, v)
    local list = bars(c, plan)
    if #list == 0 then
        plan.scenes = {}
        return {}
    end
    Tempo.read(c, plan)
    -- Small pieces first. They find the places for the rests, then they grow together.
    local star, scenes = plan.profile.difficulty, stage(plan, list, 8, 12)
    read(c, plan, scenes, v)
    Show.cast(c, plan, v)
    scenes = join(plan, scenes)
    read(c, plan, scenes, v)
    local climax = plan.climax
    plan.cast = Machines.cast(plan.profile)
    plan.signature = Signature.read(c, plan.profile, list, climax.bars, v)
    for _, scene in ipairs(scenes) do
        scene.groove = Groove.read(c, scene.bars, v)
        scene.clear = scene.stop - 0.2
    end
    hang(c, plan, scenes)
    Show.cast(c, plan, v, true)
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
    Chamber.compose(c, plan, v)
    local events = Show.compose(c, plan, v)
    -- The machine can only fall apart on the last beat of the last hot scene, so
    -- an early climax never empties the rest of the song.
    local last = plan.last
    plan.finale = last.clear - 0.05
    for _, t in ipairs(plan.beats) do
        if t > last.time and t <= last.clear then
            plan.finale = t
        end
    end
    -- All power is set free whenever the song opens up, and once more at the end.
    plan.blasts = {}
    for _, scene in ipairs(scenes) do
        plan.blasts[#plan.blasts + 1] = scene.blast and scene.time or nil
    end
    local tough = balance.duel.toughness[c.mode or "normal"]
    plan.toughness = math.max(1, tough * (plan.finish - plan.start) / 60)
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
