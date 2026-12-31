local Runtime = require("music_run.runtime")
local json = require("vendor.json")
local Run = {}
local Score = require("music_run.score")
local FX = require("audio.fx")
local Coach = require("music_run.coach")
local Habits = require("music_run.habits")
local System = require("system")
local Themes = require("music_run.themes")
local Tour = require("music_run.tour")
local Practice = require("music_run.practice")
local Clock = require("music_run.clock")
local Pad = require("front.pad")
local begin
local job
-- The song whose attacks are being designed in the background.
local design

--- The song reacts to the player. A hit muffles it for a moment, and small
-- sounds wait for the next quarter of a beat so they join the rhythm.
local function muffle(source, amount)
    if source.setFilter then
        if amount <= 0 then
            pcall(source.setFilter, source)
        else
            pcall(source.setFilter, source, { type = "lowpass", volume = 1, highgain = (1 - amount) ^ 2 })
        end
    end
end
local function respond(s, r, a)
    local t = a.time
    local dull = r.hit and math.max(0, 1 - (t - r.hit) / 1.1) or 0
    -- Before a drop the song closes like the filter of a DJ, and the drop opens it. This
    -- follows the sound itself, not the picture, which may wait for slow headphones.
    local heard, sweep = t + (s.delay or 0) / 1000, 2 * r.chart.plan.beat
    for _, at in ipairs(r.chart.plan.blasts or {}) do
        if heard < at and at - heard < sweep then
            dull = math.max(dull, 0.85 * (1 - (at - heard) / sweep) ^ 1.3)
        end
    end
    if dull > 0 or r.dull then
        muffle(s.track.source, 0.97 * dull)
        r.dull = dull > 0 or nil
    end
    if (a.rescues or 0) > (r.rescues or 0) then
        FX.play(s, "boost")
    end
    if (a.blasts or 0) > (r.blasts or 0) and a.blast.power > 5 then
        FX.play(s, "boost")
    end
    r.blasts = a.blasts or 0
    if a.broken and not r.broken then
        FX.play(s, "boost")
    end
    r.rescues, r.broken = a.rescues or 0, a.broken
    -- Every answer of the AI has a sound of its own.
    local told = Coach.latest(a)
    if told and told ~= r.told then
        FX.play(s, ({ calm = "fall", grow = "rise" })[told.choice])
    end
    r.told = told
    if a.stun and a.stun ~= r.stun then
        FX.play(s, "arrival")
    end
    r.stun = a.stun
    if a.misread and a.misread ~= r.misread then
        FX.play(s, "chime")
    end
    r.misread = a.misread
    -- A blow leaves with the key and hits on a beat. In time it sounds twice as big.
    local blow = a.blow
    if blow and blow ~= r.blow then
        FX.play(s, blow.perfect and "perfectplus" or "streak")
    elseif blow and blow.done and r.landed ~= blow then
        r.landed = blow
        FX.play(s, "impact")
        if blow.perfect then
            FX.play(s, "boost")
        end
    end
    r.blow = blow
end

local function pitch(source, x)
    if source.setPitch then
        source:setPitch(x)
    end
end

local function stop(s)
    muffle(s.track.source, 0)
    pitch(s.track.source, 1)
    s.track.source:stop()
end
--- Design the attacks of a new song in a thread. It writes them into the save folder,
-- so they are there next time even if the player did not wait.
local function compose(c)
    if
        design
        and design.id == c.audioId
        and design.quick == Themes.quick(c)
        and design.thread:isRunning()
    then
        return
    end
    if design then
        design.stop:push(true)
    end
    design = {
        id = c.audioId,
        quick = Themes.quick(c),
        channel = love.thread.newChannel(),
        stop = love.thread.newChannel(),
        thread = love.thread.newThread("music_run/designer.lua"),
        tried = 0,
    }
    design.thread:start(json.encode(c), design.channel, design.stop)
end
local function ready(s, c)
    local r = s.run
    c.duration = math.min(s.track.duration, c.duration)
    c.audioId = s.track.audioId or c.audioId
    -- The mode belongs to the level, so it is fixed before the level is written.
    c.mode = s.mode
    Themes.attach(c)
    if c.themes == nil and not s.track.id and not s.run.skip then
        s.run.mode, s.run.waiting = "design", c
        compose(c)
        return
    end
    -- The song is fitted to the player before it starts. Somebody who tries the same song
    -- again gets the same level, or nobody could learn it.
    local key = c.audioId .. (c.mode or "")
    if not s.fitted or s.fitted.key ~= key or s.fitted.on ~= (s.habits and s.adaptive ~= false) then
        local on = s.habits and s.adaptive ~= false
        s.fitted = { key = key, on = on, factor = on and Habits.tuned(Habits.load(), c.mode) or 1 }
    end
    c.personal = s.fitted.factor
    r.fitted = Habits.told(c.personal)
    r.chart = Runtime.compile(c, s.track.bossStage)
    require("music_run.stage").warm(c)
    r.start = c.plan.start
    s.track.card = require("music_run.campaign").describe(c.plan)
    if not s.track.id then
        s.ranks = s.ranks or {}
        s.ranks["card17:" .. s.track.audioId] = s.track.card
        if s.track.path then
            s.ranks["file17:" .. s.track.path] = s.track.audioId
        end
        require("profile").save(s)
    end
    begin(s)
end

local function valid(c)
    if
        type(c.duration) ~= "number"
        or type(c.selectedStart) ~= "number"
        or type(c.confidence) ~= "number"
        or c.fps ~= 25
    then
        return false
    end
    for _, k in ipairs({ "energy", "drums", "bass", "vocals", "other", "pitch", "kick", "timbre" }) do
        local layer = c.features[k]
        if type(layer) ~= "table" or math.abs(#layer - c.duration * c.fps) > 2 then
            return false
        end
        for _, v in ipairs(layer) do
            if type(v) ~= "number" or v < 0 or v > 1 then
                return false
            end
        end
    end
    for _, field in ipairs({ "beats", "downbeats" }) do
        if c[field] ~= nil and type(c[field]) ~= "table" then
            return false
        end
        local prev = -1
        for _, v in ipairs(c[field] or {}) do
            if type(v) ~= "number" or v < 0 or v <= prev or v > c.duration + 0.04 then
                return false
            end
            prev = v
        end
    end
    if c.sections ~= nil and type(c.sections) ~= "table" then
        return false
    end
    for _, section in ipairs(c.sections or {}) do
        if
            type(section) ~= "table"
            or type(section.time) ~= "number"
            or section.time < 0
            or section.time > c.duration + 0.04
            or type(section.phrase) ~= "number"
        then
            return false
        end
    end
    local last = 0
    for _, e in ipairs(c.gameplayEvents) do
        if
            type(e) ~= "table"
            or not ({ gate = true, tiles = true, ring = true, beam = true, flow = true })[e.kind]
            or type(e.time) ~= "number"
            or e.time < last
            or e.time > c.duration
            or type(e.phrase) ~= "number"
        then
            return false
        end
        last = e.time
    end
    return true
end
local function accept(s, bytes, spectral)
    local ok, c = pcall(json.decode, bytes)
    if
        not ok
        or type(c) ~= "table"
        or c.schemaVersion ~= 1
        or c.audioId ~= s.track.audioId
        or c.version ~= (spectral and "spectral-1" or "htdemucs-1")
        or type(c.features) ~= "table"
        or type(c.gameplayEvents) ~= "table"
        or #c.gameplayEvents == 0
        or not valid(c)
        or math.abs(c.duration - s.track.duration) > 0.25
    then
        s.run.mode = "error"
        return
    end
    ready(s, c)
end

function Run.open(s)
    local id = s.track.audioId
    s.run = { mode = "loading", progress = 0 }
    s.state = "run"
    stop(s)
    local cache = "mr-" .. id .. "-htdemucs-1.json"
    local saved = love.filesystem.read(cache) or love.filesystem.read("assets/" .. cache)
    if saved then
        accept(s, saved)
        -- A good map may still wait for the attacks of its song. Only a broken one goes.
        if s.run.chart or s.run.mode == "design" then
            return
        end
        love.filesystem.remove(cache)
        s.run.mode = "loading"
    end
    if s.track.id then
        ready(s, Runtime.basic(s.track))
        return
    end
    -- Without the optional analyzer every song still starts, from a quick estimate.
    local installed = System.analyzer()
    s.run.note = installed
            and "QUICK ESTIMATE   /   Full analysis is running. Open the song again in a few minutes"
        or "QUICK ESTIMATE   /   For exact drums, bass and voice see README, Full analysis"
    local provisional = love.filesystem.read("spectral-" .. id .. ".json")
    if provisional then
        accept(s, provisional, true)
        if s.run.chart or s.run.mode == "design" then
            return
        end
        s.run.mode = "loading"
    end
    if not installed then
        s.run.mode = "error"
        return
    end
    if job and not job.thread:isRunning() then
        job = nil
    end
    if job and job.id ~= id then
        s.run.mode = "busy"
        return
    end
    if not job then
        job = {
            id = id,
            channel = love.thread.newChannel(),
            thread = love.thread.newThread("music_run/worker.lua"),
        }
        job.thread:start(id, s.track.path, job.channel)
    end
end

begin = function(s, retry)
    local r = s.run
    stop(s)
    local start = r.start
    local memory
    if retry then
        memory = r.arena.memory
        start = require("music_run.memory").retry(memory, r.arena.time)
        if r.coach then
            Coach.rewind(r.coach, r.chart.plan, start, memory.marks)
        end
        require("music_run.power").rewind(memory, start)
        for _, p in ipairs(memory.parts) do
            if p.time >= start then
                if p.cleared and not p.damaged then
                    memory.clean = memory.clean - 1
                end
                p.cleared, p.damaged = nil, nil
            end
        end
    end
    if not retry then
        r.coach = s.director ~= false
                and Coach.new({
                    model = Coach.load(),
                    ratios = s.habits and Habits.ratios(Habits.load()) or nil,
                    fixed = s.adaptive == false,
                    moves = s.habits and Habits.moves(Habits.load()) or nil,
                })
            or nil
    end
    r.arena = Runtime.new(r.chart, start, s.track.duration, memory)
    r.arena.coach = r.coach
    r.arena.noAI = s.director == false
    r.arena.noAssist = s.adaptive == false
    r.key = Score.key(s.track, r)
    r.best = s.records[r.key] or 0
    r.unsaved, r.stars, r.freshStar = nil, nil, nil
    r.mode, r.count, r.hit = "count", 3, nil
    r.practice, r.task, r.shown, r.rung = nil, nil, nil, nil
    r.tick, r.rescues, r.dull, r.blasts, r.ending, r.misread = nil, nil, nil, nil, nil, nil
    muffle(s.track.source, 0)
    pitch(s.track.source, 1)
    s.track.source:setVolume(s.volume / 100)
    s.track.source:seek(start)
end
function Run.pause(s)
    local r = s.run
    if r.mode == "play" then
        s.track.source:pause()
        r.mode = "paused"
    elseif r.mode == "count" then
        r.mode = "pausedCount"
    end
end

--- Leave the run, back to where the song was chosen.
local function leave(s)
    FX.play(s, "menu", 0.8, 0.8)
    stop(s)
    s.run = nil
    s.state = s.home or "menu"
end

function Run.key(s, key)
    if s.run.guide then
        return require("music_run.guide").key(s, key)
    end
    local r = s.run
    local source = s.track.source
    key = ({ ["1"] = "f1", ["2"] = "f2", ["3"] = "f3", ["4"] = "f4", ["0"] = "home" })[key] or key
    if key == "escape" then
        if r.mode == "play" or r.mode == "count" then
            Run.pause(s)
        else
            leave(s)
        end
    elseif r.practice and (key == "q" or key == "e") then
        Practice.pace(s, key == "q" and 1 or -1)
    elseif key == "p" and (r.mode == "won" or r.mode == "lost") then
        Practice.open(s)
    elseif key == "l" and (r.mode == "won" or r.mode == "lost") then
        -- The same song on the next mode.
        s.mode = ({ easy = "normal", normal = "hell", hell = "easy" })[r.chart.mode or "normal"]
        require("profile").save(s)
        Run.open(s)
    elseif key == "return" and r.mode == "won" then
        leave(s)
    elseif key == "f1" or key == "f2" or key == "f3" or key == "f4" then
        r[key] = not r[key]
    elseif key == "space" and r.mode == "play" then
        Runtime.strike(r.arena)
    elseif r.mode == "design" and key == "return" then
        r.skip = true
        r.note = "Its own attacks are still being designed. Open the song again later"
        ready(s, r.waiting)
    elseif r.mode == "lost" and key == "return" and #r.arena.memory.checkpoints > 1 then
        begin(s, true)
    elseif key == "r" and r.chart then
        begin(s)
        -- Another try starts almost at once.
        r.count = 1.5
    elseif r.mode == "paused" and key == "return" then
        source:play()
        r.mode = "play"
    elseif r.mode == "pausedCount" and key == "return" then
        r.mode = "count"
    end
end
--- A lost song slows down like a record that is switched off, a survived one fades out.
local function finish(s, dt)
    local r, source = s.run, s.track.source
    local e = r.ending
    e.age = e.age + dt
    local u = math.min(1, e.age / e.long)
    source:setVolume(s.volume / 100 * (1 - u) ^ (e.mode == "won" and 1 or 0.5))
    if e.mode == "lost" then
        pitch(source, 1 - 0.75 * u)
    end
    if u >= 1 then
        stop(s)
        r.mode, r.ending = e.mode, nil
        FX.play(s, r.mode)
    end
end

-- The stars of the result come one after the other, each a little higher than the last.
local function reveal(s, r, dt)
    r.shown = (r.shown or 0) + dt
    local now, n = Score.stars(r.arena, r.mode == "won"), 0
    for i, goal in ipairs(Score.goals) do
        if now[goal] then
            n = n + 1
            if r.shown >= 0.35 * i and (r.rung or 0) < i then
                r.rung = i
                FX.play(s, "chime", 0.9 + 0.15 * n)
            end
        end
    end
end

function Run.update(s, dt)
    local r, source = s.run, s.track.source
    if (r.mode == "won" or r.mode == "lost") and not r.guide then
        return reveal(s, r, dt)
    end
    if r.mode == "ending" then
        return finish(s, dt)
    end
    -- Keep separation in the worker. Never change charts under a live run.
    if r.mode == "loading" or r.mode == "busy" then
        r.wait = (r.wait or 0) + dt
        if r.wait >= 1.5 then
            ready(s, Runtime.basic(s.track))
            return
        end
    end
    if r.mode == "design" then
        local v = design.channel:pop()
        while v do
            design.tried, design.heard = v.tried or design.tried, v.heard or design.heard
            v = design.channel:pop()
        end
        r.tried, r.heard = design.tried, design.heard
        if not design.thread:isRunning() then
            -- Without a result the song starts with the known machines.
            r.skip = true
            ready(s, r.waiting)
        end
    elseif r.mode == "loading" then
        local v = job.channel:pop()
        if type(v) == "number" then
            r.progress = math.min(100, v)
        elseif v then
            job = nil
            if v.ok then
                accept(s, v.data)
            else
                r.mode = "error"
            end
        elseif job.thread:getError() then
            job = nil
            r.mode = "error"
        end
    elseif r.mode == "busy" and (not job or not job.thread:isRunning()) then
        Run.open(s)
    elseif r.mode == "error" then
        ready(s, Runtime.basic(s.track))
    elseif r.mode == "count" then
        local beat = math.max(0.32, math.min(0.75, 60 / math.max(1, r.chart.bpm or 120)))
        local tick = math.floor(r.count / beat)
        if tick ~= r.tick then
            FX.play(s, "pulse")
            r.tick = tick
        end
        r.count = r.count - dt
        r.arena.entrance = (r.arena.entrance or 0) + dt / 0.9
        if r.count <= 0 then
            source:play()
            r.mode = "play"
        end
    elseif r.mode == "play" then
        local a = r.arena
        local down = love.keyboard.isDown
        local x = (down("d", "right") and 1 or 0) - (down("a", "left") and 1 or 0)
        local y = (down("s", "down") and 1 or 0) - (down("w", "up") and 1 or 0)
        local px, py, slow = Pad.stick()
        if x == 0 and y == 0 then
            x, y = px, py
        end
        -- Holding Shift moves at half speed, for the narrow gaps.
        a.focus = slow or down("lshift", "rshift")
        if a.focus then
            local k = 0.5 / math.max(1, math.sqrt(x * x + y * y))
            x, y = x * k, y * k
        end
        -- The world waits for the sound: what is heard now is what happens now.
        local late = (s.delay or 0) / 1000
        r.clock = r.clock or Clock.new()
        local t = Clock.step(r.clock, source:tell("seconds"), dt, source.getPitch and source:getPitch())
            - late
        if not source:isPlaying() then
            if a.time + late + dt + 0.2 < s.track.duration then
                r.mode = "interrupted"
                return
            end
            t = s.track.duration
        end
        local hp = a.hp
        Runtime.update(a, t, x, y)
        if a.hp < hp then
            r.hit = a.time
            FX.play(s, "hit")
        end
        respond(s, r, a)
        if r.guide then
            require("music_run.guide").follow(s)
            return
        elseif r.practice then
            Practice.follow(s)
            return
        end
        if a.hp <= 0 or a.time >= a.finish then
            local won = a.hp > 0
            r.mode, r.ending = "ending", { mode = won and "won" or "lost", age = 0, long = won and 1.4 or 1 }
            if s.habits then
                Habits.save(Habits.observe(Habits.load(), a))
            end
            local stars, fresh = Score.earn(s.ranks, r.chart.mode, s.track.audioId, Score.stars(a, won))
            r.stars, r.freshStar = stars, fresh
            r.task = Tour.finish(s.ranks, s.track.id, a, won)
            local plan = r.chart.plan
            local kept = Score.keep(s.ranks, r.chart.mode, s.track.audioId, {
                points = math.floor(a.score.points),
                share = won and 1 or (a.time - plan.start) / (a.finish - plan.start),
                hits = a.memory.hits,
            })
            r.weak = Practice.part(plan, a.memory.marks)
            if fresh or kept or r.task and r.task.fresh then
                require("profile").save(s)
            end
            local better = won and a.score.points > r.best
            if better then
                r.best = a.score.points
                s.records[r.key] = r.best
            end
            if better then
                r.unsaved = not love.filesystem.write("scores.json", json.encode(s.records))
            end
        end
    end
end
return Run
