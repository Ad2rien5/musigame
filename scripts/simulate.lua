package.path = "./src/game/?.lua;" .. package.path
local json = require("vendor.json")
local function read(path)
    local f = assert(io.open(path))
    local bytes = f:read("*a")
    f:close()
    return json.decode(bytes)
end
local c = require("music_run.runtime").compile(read(arg[1]), nil, arg[1])
c.barrage = true
local run = require("scripts.run_bot")
local model = arg[2] and read(arg[2])
local rows, results = {}, {}
for _, name in ipairs({ "still", "corner", "aggressive", "cautious", "circle", "guided", "human", "grazer" }) do
    for i, scenario in ipairs({ { 0.15, 640, 360 }, { 0.25, 305, 215 }, { 0.35, 965, 510 } }) do
        local hits, a = run(c, name, { model = model, delay = scenario[1], x = scenario[2], y = scenario[3] })
        local label = name .. "_" .. i
        local n = 0
        for _ in pairs(a.stats.kinds) do
            n = n + 1
        end
        results[label] = {
            hits = hits,
            won = a.hp > 0,
            seconds = a.time - a.from,
            diversity = n,
            difficulty = c.plan.profile.difficulty,
            duration = c.plan.finish - c.plan.start,
            boss = c.plan.profile.boss,
            rejected = a.stats.rejected,
            skipped = a.stats.skipped,
            kinds = a.stats.kinds,
        }
        for _, example in ipairs(a.trace) do
            local e = example.event
            if e.damaged or (not e.held and e.stop <= a.time) then
                rows[#rows + 1] = { example.x, e.damaged and 1 or 0 }
            end
        end
    end
end
print(json.encode({ results = results, rows = rows }))
