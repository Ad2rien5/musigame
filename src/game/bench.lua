-- Measures how smooth the real game is: love src/game --bench [seconds] [song ...] [fullscreen] [free] [plain] [look]
-- It plays the middle of some songs, cannot lose and uses its own save folder. Every slow
-- frame is written down with what the game was doing. Close other programs first. `look`
-- also puts pictures of four window shapes into the save folder.
local Tracks = require("audio.tracks")
local B = {}
local clock = love.timer.getTime

local function log(...)
    print(string.format(...))
    io.stdout:flush()
end

local function rank(list, share)
    local sorted = {}
    for i, x in ipairs(list) do
        sorted[i] = x
    end
    table.sort(sorted)
    return sorted[math.max(1, math.ceil(share * #sorted))] or 0
end

--- Numbers of one song. `frames` holds one entry per picture.
local function report(name, frames)
    local whole, work, show, steps, calls, still, slow = {}, {}, {}, {}, 0, 0, 0
    for i, f in ipairs(frames) do
        whole[i], work[i], show[i] = f.whole, f.update + f.draw, f.show
        steps[i] = f.step
        still = still + (f.step < 1 and 1 or 0)
        slow = slow + (f.whole > 25 and 1 or 0)
        calls = calls + f.calls
    end
    local usual, uneven = rank(steps, 0.5), {}
    for i, x in ipairs(steps) do
        uneven[i] = math.abs(x - usual)
    end
    log(
        "%-9s %4d frames   frame p50 %.1f p99 %.1f max %.1f   Lua p50 %.1f p99 %.1f max %.1f ms",
        name,
        #frames,
        rank(whole, 0.5),
        rank(whole, 0.99),
        rank(whole, 1),
        rank(work, 0.5),
        rank(work, 0.99),
        rank(work, 1)
    )
    log(
        "          lost pictures %d   world stood still %.1f%%   step of the world %.1f ms, off by p95 %.1f p99 %.1f   draw calls %.0f",
        slow,
        100 * still / math.max(1, #frames),
        usual,
        rank(uneven, 0.95),
        rank(uneven, 0.99),
        calls / math.max(1, #frames)
    )
    table.sort(frames, function(a, b)
        return a.whole > b.whole
    end)
    for i = 1, math.min(5, #frames) do
        local f = frames[i]
        log(
            "          %6.2f s   %.1f ms = update %.1f + draw %.1f + screen %.1f + rest %.1f   memory %+.0f KB   %s",
            f.time,
            f.whole,
            f.update,
            f.draw,
            f.show,
            f.whole - f.update - f.draw - f.show,
            f.memory,
            f.events
        )
    end
end

function B.start(s, args)
    local long = tonumber(args[2]) or 40
    local songs, known = {}, {}
    for _, entry in ipairs(Tracks.catalog()) do
        known[entry.id] = true
    end
    for i = 3, #args do
        songs[#songs + 1] = known[args[i]] and args[i] or nil
        if args[i] == "fullscreen" then
            love.window.setFullscreen(true, "desktop")
        elseif args[i] == "free" then
            -- Without waiting for the screen, to see what a picture really costs.
            love.window.setVSync(0)
        elseif args[i] == "look" then
            s.look = true
        elseif args[i] == "plain" then
            s.plain = true
        end
    end
    if #songs == 0 then
        songs = { "orbit", "complex", "nova" }
    end
    local update, draw, present, down = love.update, love.draw, love.graphics.present, love.keyboard.isDown
    local now, frames, last, arena, index = {}, nil, nil, nil, 0
    love.focus = nil
    love.errorhandler = function(text)
        log("FAIL %s", debug.traceback(tostring(text)))
        return function()
            return 1
        end
    end
    -- A ship that keeps flying loops.
    love.keyboard.isDown = function(...)
        local t = frames and #frames / 40 or 0
        for _, key in ipairs({ ... }) do
            if
                key == "d" and math.sin(t) > 0.3
                or key == "a" and math.sin(t) < -0.3
                or key == "s" and math.cos(0.8 * t) > 0.3
                or key == "w" and math.cos(0.8 * t) < -0.3
            then
                return true
            end
        end
        return false
    end
    s.effects, s.shake, s.mode, s.volume, s.sfx = not s.plain, true, "normal", 0, 0

    local function script()
        while s.state ~= "menu" do
            coroutine.yield()
        end
        for _, name in ipairs(songs) do
            if s.track.id == name then
                love.keypressed("return")
            end
            while s.track.id ~= name do
                -- The next song of the menu opens by itself.
                local before = s.track.id
                love.keypressed("d")
                while s.track.id == before do
                    coroutine.yield()
                end
                while s.track.id ~= name and s.state == "run" do
                    love.keypressed("escape")
                    coroutine.yield()
                end
            end
            while not (s.run and s.run.arena and s.run.mode == "play") do
                coroutine.yield()
            end
            -- The start of the run on its own, then the busy part of the song.
            frames, last, arena, index = {}, nil, s.run.arena, s.run.arena.index
            for _ = 1, 20 do
                coroutine.yield()
            end
            local opening = 0
            for _, f in ipairs(frames) do
                opening = math.max(opening, f.update + f.draw)
            end
            frames = nil
            log("%-9s slowest frame of the start: %.1f ms of Lua", name, opening)
            s.track.source:seek(arena.from + 0.3 * (arena.finish - arena.from))
            arena.immune = math.huge
            for _ = 1, 30 do
                coroutine.yield()
            end
            for i, size in
                ipairs(s.look and { { 1280, 720 }, { 1280, 800 }, { 900, 680 }, { 1400, 600 } } or {})
            do
                love.window.setMode(size[1], size[2], { resizable = true })
                arena.hp, arena.score.flow = 7 - i, 100
                arena.immune = i % 2 == 0 and math.huge or 0
                for _ = 1, 25 do
                    coroutine.yield()
                end
                love.graphics.captureScreenshot(string.format("look-%s-%d.png", name, i))
                coroutine.yield()
                arena.immune = math.huge
            end
            frames, last, arena, index = {}, nil, s.run.arena, s.run.arena.index
            local stop = clock() + long
            while clock() < stop and s.run.mode == "play" do
                coroutine.yield()
            end
            local seen = frames
            frames = nil
            report(name, seen)
            for _ = 1, 3 do
                if s.state == "run" then
                    love.keypressed("escape")
                    coroutine.yield()
                end
            end
        end
    end
    local step = coroutine.create(script)

    love.update = function(dt)
        local at = clock()
        if frames and last then
            -- The frame that began with the last update ends here.
            now.whole = 1000 * (at - last)
            if now.draw then
                frames[#frames + 1] = now
            end
        end
        last, now = at, { memory = collectgarbage("count") }
        local before = arena and arena.time or 0
        update(dt)
        now.update = 1000 * (clock() - at)
        if arena then
            now.step, now.time = 1000 * (arena.time - before), arena.time
            local shots = {}
            for i = index, arena.index - 1 do
                local q = arena.memory.events[i]
                shots[#shots + 1] = tostring(q.shot or q.pattern)
            end
            now.events, index = table.concat(shots, " "), arena.index
        end
        local ok, text = coroutine.resume(step)
        if not ok then
            log("FAIL %s", tostring(text))
            love.event.quit(1)
        elseif coroutine.status(step) == "dead" then
            love.event.quit(0)
        end
    end
    love.draw = function()
        local at = clock()
        draw()
        now.draw = 1000 * (clock() - at)
    end
    love.graphics.present = function()
        now.calls = love.graphics.getStats().drawcalls
        local at = clock()
        present()
        now.show = 1000 * (clock() - at)
        now.memory = collectgarbage("count") - (now.memory or 0)
    end
    local w, h = love.graphics.getPixelDimensions()
    log("picture %d x %d", w, h)
    log(
        "%s   LOVE %d.%d   vsync %s   screen %s Hz   songs %d",
        love.system.getOS(),
        select(1, love.getVersion()),
        select(2, love.getVersion()),
        tostring(love.window.getVSync()),
        tostring(select(3, love.window.getMode()).refreshrate),
        #Tracks.catalog()
    )
end

return B
