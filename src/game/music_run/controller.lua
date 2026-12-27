local Runtime = require("music_run.runtime")
local json = require("vendor.json")
local Run = {}
local Score = require("music_run.score")
local FX = require("audio.fx")
local begin
local job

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
    if (a.traps or 0) > (r.traps or 0) or a.broken and not r.broken then
        FX.play(s, "boost")
    end
    r.rescues, r.traps, r.broken = a.rescues or 0, a.traps or 0, a.broken
end

local function stop(s)
    muffle(s.track.source, 0)
    s.track.source:stop()
end
local designer
--- The designer works on its own copy. The running chart changes only here,
-- before the count, and never during play.
local function adopt(s, any)
    local r = s.run
    local Habits = require("music_run.habits")
    local Designer = require("music_run.designer")
    local ok, saved = pcall(json.decode, love.filesystem.read(Designer.file(r.chart)) or "")
    if ok and Designer.valid(r.chart, saved) then
        -- A personal level is only replaced when the player clearly changed.
        local old, new = type(saved.person) == "table" and saved.person or {}, r.person or {}
        if not any and Habits.drift(old, new) > 0.4 then
            return false
        end
        r.chart = Runtime.redesign(r.chart, saved.design)
        r.design = saved
        return true
    end
end
local function design(s, c, bytes)
    if require("music_run.designer").paused or not bytes or s.director == false or not c.plan.slots or #c.plan.slots < 3 then
        return false
    end
    local Habits = require("music_run.habits")
    local known = s.habits and Habits.load()
    s.run.person = known and known.runs >= 3 and Habits.ratios(known) or nil
    s.run.reason = s.run.person and Habits.reason(known, c.plan.cast)
    if adopt(s) then
        return false
    end
    if designer and designer.thread:isRunning() then
        -- Leave a search for another song. It can start again next time.
        designer.stop:push(true)
        return false
    end
    designer = { channel = love.thread.newChannel(), stop = love.thread.newChannel() }
    designer.thread = love.thread.newThread("music_run/design_worker.lua")
    designer.thread:start("lead", bytes, s.track.duration, s.track.bossStage, designer.channel, designer.stop, nil, s.run.person and json.encode(s.run.person))
    s.run.mode, s.run.board = "designing", { drafts = 0, played = {}, wait = 0 }
    return true
end
local function ready(s, c, bytes)
    local r = s.run
    c.duration = math.min(s.track.duration, c.duration)
    c.audioId = s.track.audioId or c.audioId
    -- The mode belongs to the level, so it is fixed before the level is written.
    c.mode = s.mode
    r.chart = Runtime.compile(c, s.track.bossStage)
    r.start = c.plan.start
    local z = c.plan.profile
    s.track.card = { difficulty = z.difficulty, boss = z.boss, length = c.plan.finish - r.start }
    if not s.track.id then
        s.ranks = s.ranks or {}
        s.ranks["card17:" .. s.track.audioId] = s.track.card
        if s.track.path then
            s.ranks["file17:" .. s.track.path] = s.track.audioId
        end
        require("profile").save(s)
    end
    if not design(s, c, bytes) then
        begin(s)
    end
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
    -- A quick estimate is replaced by the full analysis soon. Design only that.
    ready(s, c, not spectral and bytes or nil)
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
        if s.run.chart then
            return
        end
        love.filesystem.remove(cache)
        s.run.mode = "loading"
    end
    if s.track.id then
        ready(s, Runtime.basic(s.track))
        return
    end
    local provisional = love.filesystem.read("spectral-" .. id .. ".json")
    if provisional then
        accept(s, provisional, true)
        if s.run.chart then
            return
        end
        s.run.mode = "loading"
    end
    local root = (os.getenv("HOME") or "") .. "/Library/Application Support/MusigameAnalyzer/"
    if love.system.getOS() ~= "OS X" then
        s.run.mode = "error"
        return
    end
    local file = io.open(root .. "analyze.py", "r")
    if not file then
        s.run.mode = "error"
        return
    end
    file:close()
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
        job.thread:start(
            id,
            s.track.id and "assets/" .. s.track.id .. ".ogg" or s.track.path,
            s.track.id ~= nil,
            job.channel
        )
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
        r.model = s.director ~= false and require("music_run.risk").load() or nil
    end
    r.arena = Runtime.new(r.chart, start, s.track.duration, false, memory, r.model)
    r.arena.noAI = s.director == false
    r.arena.noAssist = s.adaptive == false
    r.key = Score.key(s.track, r)
    r.best = s.records[r.key] or 0
    r.cleanBest = s.records[r.key .. "|clean"] or 0
    r.unsaved = nil
    r.mode, r.count, r.hit = "count", 3, nil
    r.tick, r.rescues, r.dull, r.blasts = nil, nil, nil, nil
    muffle(s.track.source, 0)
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

function Run.key(s, key)
    if s.run.guide then
        return require("music_run.guide").key(s, key)
    end
    local r = s.run
    local source = s.track.source
    key = ({ ["1"] = "f1", ["2"] = "f2", ["3"] = "f3", ["4"] = "f4", ["0"] = "home" })[key] or key
    if r.mode == "designing" then
        if key == "escape" then
            designer.stop:push(true)
            s.run, s.state = nil, "menu"
        elseif key == "return" then
            -- Play the last level of this song now, or its default one.
            designer.stop:push(true)
            adopt(s, true)
            begin(s)
        end
        return
    end
    if key == "escape" then
        if r.mode == "play" or r.mode == "count" then
            Run.pause(s)
        else
            stop(s)
            s.run = nil
            s.state = "menu"
        end
    elseif key == "f1" or key == "f2" or key == "f3" or key == "f4" then
        r[key] = not r[key]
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
function Run.update(s, dt)
    local r, source = s.run, s.track.source
    -- Keep separation in the worker. Never change charts under a live run.
    if r.mode == "loading" or r.mode == "busy" then
        r.wait = (r.wait or 0) + dt
        if r.wait >= 1.5 then
            ready(s, Runtime.basic(s.track))
            return
        end
    end
    if r.mode == "designing" then
        local board = r.board
        board.wait = board.wait + dt
        local v = designer.channel:pop()
        while v do
            if v.done then
                adopt(s)
                begin(s)
                return
            end
            board.drafts = v.drafts or board.drafts
            if v.plays then
                board.plays = v.plays
            elseif v.final then
                board.finals = (board.finals or 0) + 1
            else
                board.played[#board.played + 1] = v.value
            end
            v = designer.channel:pop()
        end
        if designer.thread:getError() or board.wait > 30 then
            designer.stop:push(true)
            begin(s)
        end
        return
    end
    if r.mode == "loading" then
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
        if r.count <= 0 then
            source:play()
            r.mode = "play"
        end
    elseif r.mode == "play" then
        local a = r.arena
        local down = love.keyboard.isDown
        local x = (down("d", "right") and 1 or 0) - (down("a", "left") and 1 or 0)
        local y = (down("s", "down") and 1 or 0) - (down("w", "up") and 1 or 0)
        -- Holding Shift moves at half speed, for the narrow gaps.
        a.focus = down("lshift", "rshift")
        if a.focus then
            local k = 0.5 / math.max(1, math.sqrt(x * x + y * y))
            x, y = x * k, y * k
        end
        if r.guide then
            local hp = a.hp
            local before = a.time
            Runtime.update(a, a.time + dt, x, y)
            for _, beat in ipairs(a.chart.beats) do
                if before < beat and a.time >= beat then
                    FX.play(s, "pulse")
                    break
                end
            end
            if a.hp < hp then
                r.hit = a.time
            end
            a.hp = math.max(1, a.hp)
            if a.time >= a.finish then
                r.mode = "won"
            end
            return
        end
        local t = source:tell("seconds")
        if not source:isPlaying() then
            if a.time + dt + 0.2 < s.track.duration then
                r.mode = "interrupted"
                return
            end
            t = s.track.duration
        end
        local hp = a.hp
        Runtime.update(a, t, x, y)
        if a.hp < hp then
            r.hit = t
            FX.play(s, "hit")
        end
        respond(s, r, a)
        if a.hp <= 0 or a.time >= a.finish then
            stop(s)
            r.mode = a.hp <= 0 and "lost" or "won"
            FX.play(s, r.mode)
            if s.habits then
                local Habits = require("music_run.habits")
                Habits.save(Habits.observe(Habits.load(), a))
            end
            if r.mode == "won" then
                local rank, stars = Score.rank(a)
                local id = Score.clear(r.chart.mode, s.track.audioId)
                local old = s.ranks[id]
                if type(old) ~= "table" or stars > old.stars or (stars == old.stars and rank == "S") then
                    s.ranks[id] = { rank = rank, stars = stars }
                end
                require("profile").save(s)
            end
            -- Clean patterns count in lost runs too, so every try can set a record.
            local clean = a.chart.plan.scenes and require("music_run.power").clean(a) or 0
            local better = clean > (r.cleanBest or 0)
            if better then
                s.records[r.key .. "|clean"] = clean
            end
            if r.mode == "won" and a.score.points > r.best then
                r.best = a.score.points
                s.records[r.key] = r.best
                better = true
            end
            if better then
                r.unsaved = not love.filesystem.write("scores.json", json.encode(s.records))
            end
        end
    end
end
return Run
