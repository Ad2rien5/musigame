local Runtime = require("music_run.runtime")
local json = require("vendor.json")
local Run = {}
local Score = require("music_run.score")
local Memory = require("music_run.memory")
local job

local function stop(s)
    s.track.source:stop()
    s.run.preview = false
end
local function ready(s, c)
    local r = s.run
    r.chart = Runtime.prepare(c)
    r.start = math.min(math.max(0, c.selectedStart), math.max(0, s.track.duration - 60))
    if r.full then
        r.quick, r.start = r.start, 0
    end
    r.mode = "ready"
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

function Run.open(s, full)
    local id = s.track.audioId
    s.run = { mode = "loading", progress = 0, full = full }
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

local function begin(s, retry)
    local r = s.run
    stop(s)
    local memory = retry and r.arena.memory
    local start = retry and Memory.retry(memory, r.arena.time) or r.start
    if not retry then
        r.model = s.director ~= false and require("music_run.risk").load() or nil
    end
    r.arena = Runtime.new(r.chart, start, s.track.duration, r.full, memory, r.model)
    r.arena.noAI = s.director == false
    r.arena.noAssist = s.adaptive == false
    r.key = Score.key(s.track, r)
    r.best = s.records[r.key] or 0
    r.unsaved = nil
    r.mode, r.count, r.hit = "count", 2, nil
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
    elseif r.preview then
        stop(s)
    end
end
function Run.seek(s, at)
    if s.run.full then
        return
    end
    stop(s)
    s.run.start = math.max(0, math.min(s.track.duration - 60, at))
end

function Run.key(s, key)
    if s.run.guide then
        return require("music_run.guide").key(s, key)
    end
    local r = s.run
    local source = s.track.source
    key = ({ ["1"] = "f1", ["2"] = "f2", ["3"] = "f3", ["0"] = "home" })[key] or key
    if key == "escape" then
        if r.mode == "play" or r.mode == "count" then
            Run.pause(s)
        elseif r.arena then
            stop(s)
            r.arena = nil
            r.mode = "ready"
        else
            stop(s)
            s.run = nil
            s.state = "menu"
        end
    elseif key == "f1" or key == "f2" or key == "f3" then
        r[key] = not r[key]
    elseif key == "b" and r.mode == "ready" and r.chart.basic then
        stop(s)
        Run.open(s, r.full)
    elseif key == "b" and not r.arena then
        stop(s)
        ready(s, Runtime.basic(s.track))
    elseif key == "r" and r.chart then
        begin(s)
    elseif r.full and r.mode == "lost" and key == "return" then
        begin(s, true)
    elseif r.mode == "paused" and key == "return" then
        source:play()
        r.mode = "play"
    elseif r.mode == "pausedCount" and key == "return" then
        r.mode = "count"
    elseif r.mode == "ready" then
        if key == "return" then
            begin(s)
        elseif key == "tab" then
            stop(s)
            r.full = not r.full
            if r.full then
                r.quick = r.start
                r.start = 0
            else
                r.start = r.quick
            end
        elseif key == "left" or key == "right" then
            local step = love.keyboard.isDown("lshift", "rshift") and 5 or 1
            Run.seek(s, r.start + (key == "left" and -step or step))
        elseif key == "home" then
            Run.seek(s, r.chart.selectedStart)
        elseif key == "m" then
            if r.preview then
                stop(s)
            else
                source:setVolume(s.volume / 100)
                source:seek(r.start)
                source:play()
                r.preview = true
            end
        end
    end
end
function Run.update(s, dt)
    local r, source = s.run, s.track.source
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
        Run.open(s, r.full)
    elseif r.mode == "count" then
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
        if r.guide then
            local hp = a.hp
            Runtime.update(a, a.time + dt, x, y)
            if a.hp < hp then
                r.hit = a.time
            end
            if a.time >= a.finish or a.hp <= 0 then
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
        end
        if a.hp <= 0 or a.time >= a.finish then
            stop(s)
            r.mode = a.hp <= 0 and "lost" or "won"
            if r.mode == "won" and a.score.points > r.best then
                r.best = a.score.points
                s.records[r.key] = r.best
                r.unsaved = not love.filesystem.write("scores.json", json.encode(s.records))
            end
        end
    elseif
        r.preview and (not source:isPlaying() or (not r.full and source:tell("seconds") >= r.start + 60))
    then
        stop(s)
    end
end
return Run
