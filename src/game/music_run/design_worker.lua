-- Two roles share this file. The lead searches for a level. Its helpers each
-- keep a copy of the chart and let simulated players finish drafts on it.
require("love.filesystem")
require("love.timer")
require("love.thread")
require("love.system")
-- With a window open LÖVE cannot give this thread's compiler enough memory.
-- It would start over all the time, so the plain interpreter is far faster.
if jit then
    jit.off()
end
local role, bytes, duration, boss, out, stop, jobs, person = ...
local json = require("vendor.json")
person = person and json.decode(person)
local Designer = require("music_run.designer")
local function open()
    local c = json.decode(bytes)
    c.duration = math.min(duration, c.duration)
    return require("music_run.runtime").compile(c, boss)
end

if role == "helper" then
    local ok, problem = pcall(function()
        local c, last, design = open(), nil, nil
        while true do
            local job = jobs:demand()
            if job == "quit" then
                return
            end
            if job.design ~= last then
                last, design = job.design, json.decode(job.design)
            end
            if not stop:peek() then
                out:push({ index = job.index, hits = Designer.run(c, design, job.player, person) })
            end
        end
    end)
    if not ok then
        out:push({ problem = tostring(problem) })
    end
    return
end

local todo, results, helpers = love.thread.newChannel(), love.thread.newChannel(), {}
local ok, value = pcall(function()
    local c, plays = open(), 0
    for i = 1, math.max(2, math.min(4, love.system.getProcessorCount() - 2)) do
        helpers[i] = love.thread.newThread("music_run/design_worker.lua")
        helpers[i]:start("helper", bytes, duration, boss, results, stop, todo, person and json.encode(person))
    end
    local from = love.timer.getTime()
    local result = Designer.search(c, function(drafts, played, score, best, final)
        out:push({ drafts = drafts, played = played, value = score, best = best, final = final })
        return stop:peek() and "quit" or love.timer.getTime() - from > 9 and "end"
    end, {
        person = person,
        play = function(list)
            local hits = {}
            for i, job in ipairs(list) do
                todo:push({ index = i, design = json.encode(job[1]), player = job[2] })
            end
            for _ = 1, #list do
                local r
                repeat
                    r = results:demand(0.2)
                    if stop:peek() then
                        return nil
                    end
                until r
                assert(r.hits, r.problem)
                hits[r.index], plays = r.hits, plays + 1
                out:push({ plays = plays })
            end
            return hits
        end,
    })
    if stop:peek() then
        return "stopped"
    end
    assert(love.filesystem.write(Designer.file(c), json.encode(result)))
    return "saved"
end)
for _ in ipairs(helpers) do
    todo:push("quit")
end
out:push({ done = true, ok = ok, state = tostring(value) })
