-- A self test of the real game: love src/game --smoke [full]
-- It opens every bundled song and one unknown file with a foreign name, looks at
-- scenes all over each song, plays one to the end and leaves with 0 or 1. With
-- `full` it also waits for the optional analysis. Pictures go to the save folder.
local System = require("system")
local Tracks = require("audio.tracks")
local T = {}

local function log(...)
    print(string.format(...))
    io.stdout:flush()
end

--- Twelve seconds of clicks and tones as a WAV file.
local function wave(high)
    local rate, data = 11025, {}
    for i = 0, 12 * rate - 1 do
        local t = i / rate
        local beat = t % 0.5
        local x = 0.6 * math.exp(-22 * beat) * math.sin(2 * math.pi * 70 * beat)
            + 0.2 * math.sin(2 * math.pi * (high or 1) * (330 + 110 * math.floor(t / 2 % 4)) * t)
        data[#data + 1] = love.data.pack("string", "<i2", math.floor(30000 * x))
    end
    local body = table.concat(data)
    return "RIFF"
        .. love.data.pack("string", "<I4", 36 + #body)
        .. "WAVEfmt "
        .. love.data.pack("string", "<I4I2I2I4I4I2I2", 16, 1, 1, rate, 2 * rate, 2, 16)
        .. "data"
        .. love.data.pack("string", "<I4", #body)
        .. body
end

--- The script. Every yield is one real frame of the game.
local function script(s, full)
    local function wait(ready, what, limit)
        local from = love.timer.getTime()
        while not ready() do
            assert(love.timer.getTime() - from < (limit or 120), "timeout: " .. what)
            coroutine.yield()
        end
    end
    local function picture(name)
        wait(function()
            return s.fade == 0
        end, "a clear picture")
        love.graphics.captureScreenshot("smoke-" .. name .. ".png")
        coroutine.yield()
        coroutine.yield()
    end
    local function visit(name, whole, limit)
        wait(function()
            return s.run and s.run.arena
        end, name, limit)
        local r = s.run
        local a, plan = r.arena, r.chart.plan
        assert(#plan.scenes > 0, name .. " has no scenes")
        coroutine.yield()
        r.count = 0
        wait(function()
            return r.mode == "play"
        end, name .. " playback")
        a.immune = math.huge
        for i, scene in ipairs(plan.scenes) do
            if whole or i % 4 == 2 then
                -- Seeking simulates everything in between, like a slow computer would.
                local at = (scene.time + scene.stop) / 2
                if at > a.time then
                    s.track.source:seek(at)
                end
                for _ = 1, 4 do
                    coroutine.yield()
                end
                assert(r.mode == "play", name .. " stopped with " .. r.mode)
                if whole then
                    picture(string.format("%02d-%s", i, scene.machine))
                end
            end
        end
        if whole then
            -- The one key of the player, while a pattern is still on.
            a.score.flow = 100
            love.keypressed("space")
            assert(a.blow and a.score.flow < 100, "the strike does not leave")
            s.track.source:seek(math.max(a.time, a.finish - 0.2))
            wait(function()
                return r.mode == "won"
            end, name .. " result")
            picture("result")
        end
        log(
            "ok   %-10s %2d scenes   %d stars   %s",
            name,
            #plan.scenes,
            plan.profile.difficulty,
            r.chart.basic and "quick estimate" or "full map"
        )
        return r
    end
    local function leave()
        for _ = 1, 3 do
            if s.state == "run" then
                love.keypressed("escape")
                coroutine.yield()
            end
        end
        assert(s.state == "menu", "no way back to the menu")
    end
    wait(function()
        return s.state == "menu"
    end, "menu")
    s.effects, s.shake = true, true
    local function press(...)
        for _, key in ipairs({ ... }) do
            love.keypressed(key)
            coroutine.yield()
        end
    end
    picture("menu")
    -- Through every screen and back, with the arrows only.
    press("down", "return")
    assert(s.state == "songs" and #s.catalog >= 14, "no songs")
    press("down", "down", "right")
    picture("songs")
    press("escape", "down", "return")
    assert(s.state == "tour", "no tour")
    picture("tour")
    press("right", "down", "escape", "down", "down", "return")
    assert(s.state == "settings", "no settings")
    local colors = s.colors
    press("tab", "down", "down", "down", "down", "return")
    assert(s.colors ~= colors, "the colors do not change")
    picture("settings")
    press("return", "escape", "down")
    assert(s.state == "menu" and s.focus == 1, "lost in the menu")
    s.mode = "easy"
    press("return")
    local first = visit(s.track.id, true)
    -- One hit is enough to practice the bars around it.
    local marks = first.arena.memory.marks or {}
    marks[#marks + 1] = { kind = "hit", time = first.start + 20 }
    first.arena.memory.marks = marks
    press("p")
    assert(first.practice and first.mode == "count", "no practice")
    first.count = 0
    wait(function()
        return first.arena.time > first.practice.from + 2
    end, "practice")
    press("q")
    picture("practice")
    s.track.source:seek(first.practice.to - 0.2)
    wait(function()
        return first.practice.rounds == 1
    end, "a round of practice")
    leave()
    -- A stop of the tour leads back to the map.
    press("b", "return")
    wait(function()
        return s.run and s.run.arena
    end, "a stop of the tour")
    wait(function()
        return s.run.count < 1.6
    end, "the entrance")
    picture("count")
    press("escape", "escape")
    assert(s.state == "tour", "no way back to the tour")
    press("escape")
    for _ = 2, #Tracks.catalog() do
        local before = s.track.id
        love.keypressed("d")
        wait(function()
            return s.track.id ~= before
        end, "next song")
        local r = visit(s.track.id)
        assert(not r.chart.basic, s.track.id .. " has no full map")
        leave()
    end
    -- Somebody without Python opens a song with Turkish letters in its name.
    local analyzer = System.analyzer
    System.analyzer = function()
        return false
    end
    -- These two test files are new songs in every run, so what an earlier run left has to go.
    local sounds = { ["Şarkı ğ.wav"] = wave(), ["other.wav"] = wave(1.5) }
    for name, bytes in pairs(sounds) do
        local id = love.data.encode("string", "hex", love.data.hash("sha256", bytes))
        for _, left in ipairs({ "themes18-%s", "mr-%s-htdemucs-1", "v3-beat-%s", "v3-notes-%s" }) do
            love.filesystem.remove(left:format(id) .. ".json")
        end
        assert(love.filesystem.write(name, bytes))
    end
    local path = love.filesystem.getSaveDirectory() .. "/Şarkı ğ.wav"
    assert(System.exists(path) and not System.exists(path .. "x"), "file names with foreign letters")
    local file = {
        getFilename = function()
            return path
        end,
    }
    love.filedropped(file)
    -- The AI designs its attacks. A player may start without them.
    wait(function()
        return s.run and s.run.mode == "design" and (s.run.tried or 0) > 0
    end, "design")
    picture("design")
    love.keypressed("return")
    local r = visit("skipped")
    assert(r.chart.basic and r.chart.ear and r.note, "no quick estimate")
    assert(not r.chart.themes, "themes from nowhere")
    leave()
    -- Another new song stops the design, and nothing breaks.
    love.filedropped({
        getFilename = function()
            return love.filesystem.getSaveDirectory() .. "/other.wav"
        end,
    })
    wait(function()
        return s.run and s.run.mode == "design"
    end, "second design")
    leave()
    love.filedropped(file)
    r = visit("unknown", nil, 400)
    local id = s.track.audioId
    assert(love.filesystem.getInfo("themes18-" .. id .. ".json"), "the design was not saved")
    log("ok   design     %s", r.chart.themes and "attacks of its own" or "nothing fair found")
    leave()
    love.filedropped(file)
    wait(function()
        return s.run and (s.run.arena or s.run.mode == "design")
    end, "saved design")
    assert(s.run.arena, "designed twice")
    leave()
    love.keypressed("t")
    coroutine.yield()
    assert(s.run and s.run.guide)
    for i = 1, #require("music_run.guide").lessons do
        assert(s.run.mode == "play" and s.run.lesson == i, "tutorial lesson " .. i)
        picture("tutorial-" .. i)
        love.keypressed("return")
    end
    assert(s.run.mode == "won", "the tutorial has no end")
    picture("tutorial")
    love.keypressed("escape")
    assert(s.state == "menu" and not s.run, "no way out of the tutorial")
    if full then
        -- The same file again, this time with the analyzer that is installed here.
        System.analyzer = analyzer
        assert(System.analyzer() and System.analyzer("beats"), "the analyzer is not installed")
        love.filedropped(file)
        visit("analysis", nil, 400)
        leave()
        wait(function()
            return love.filesystem.getInfo("mr-" .. id .. "-htdemucs-1.json")
                and not love.filesystem.getInfo("mr-" .. id .. ".audio")
        end, "full analysis", 900)
        assert(love.filesystem.getInfo("v3-beat-" .. id .. ".json"), "no beats")
        love.filedropped(file)
        assert(not visit("analysed").chart.basic, "the full map was not used")
        leave()
    end
end

function T.start(s, full)
    local step, update = coroutine.create(script), love.update
    local from = love.timer.getTime()
    local function fail(text)
        log("FAIL %s", tostring(text))
        love.event.quit(1)
    end
    love.focus = nil
    -- The usual error screen would wait for a person.
    love.errorhandler = function(text)
        log("FAIL %s", debug.traceback(tostring(text)))
        return function()
            return 1
        end
    end
    love.threaderror = function(_, text)
        fail(text)
    end
    love.update = function(dt)
        local ok, text = pcall(update, dt)
        if ok and s.message and s.message:find("^Could not") then
            ok, text = false, s.message
        end
        if ok then
            ok, text = coroutine.resume(step, s, full)
        end
        if not ok then
            fail(text)
        elseif coroutine.status(step) == "dead" then
            log(
                "PASS: %s   %s   %.0f s",
                love.system.getOS(),
                love.filesystem.getSaveDirectory():match("[^/\\]+$"),
                love.timer.getTime() - from
            )
            love.event.quit(0)
        end
    end
end

return T
