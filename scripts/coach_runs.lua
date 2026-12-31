-- Let simulated players of different skill play one song in every mode while the
-- choices of the AI are drawn by lot. Every finished scene is one example: what
-- was known at the choice, whether the player was hit after it, and the choice.
-- lua scripts/coach_runs.lua <map> [model]
-- With a model the lot is replaced by the AI, and by no AI, to compare both.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Coach = require("music_run.coach")
local run = require("music_run.pilot")
local function read(path)
    local f = assert(io.open(path))
    local bytes = f:read("*a")
    f:close()
    return bytes
end
local raw = read(arg[1])
-- A local song keeps its own attacks next to its map. Bundled songs find theirs in the game.
local own = io.open((arg[1]:gsub("mr%-(%x+).-$", "themes18-%1.json")))
local themes = own and J.decode(own:read("*a")) or nil
if own then
    own:close()
end
local model = arg[2] and assert(Coach.decode(read(arg[2])))
-- The same numbers on every computer: a small generator with a seed of its own.
local seed = tonumber(arg[1]:match("mr%-(%x%x%x%x%x%x)") or "1", 16)
    + 7919 * (tonumber(os.getenv("ROUND") or 0))
local function lot(n)
    seed = (seed * 48271 + 11) % 2147483647
    return 1 + math.floor(seed / 2147483647 * n)
end
local players = {
    { "quick", "human", 0.17, 640, 500 },
    { "good", "human", 0.25, 560, 520 },
    { "usual", "human", 0.33, 720, 420 },
    -- A newcomer, whose hits are close to those of real first runs.
    { "new", "human", 0.42, 640, 460, true },
    { "still", "still", nil, 640, 520 },
}
local rows, results, card = {}, {}, nil
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c = J.decode(raw)
    c.mode, c.themes = mode, themes
    -- With its path, a local song also finds the layers that lie next to its map.
    c = M.compile(c, nil, arg[1])
    local plan = c.plan
    card =
        { length = plan.finish - plan.start, difficulty = plan.profile.difficulty, boss = plan.profile.boss }
    for _, p in ipairs(players) do
        for _, with in ipairs(model and { false, true } or { true }) do
            local coach = with
                    and Coach.new({
                        model = model,
                        force = not model and function()
                            return Coach.choices[lot(#Coach.choices)]
                        end or nil,
                    })
                or nil
            local hits, a = run(c, p[2], {
                delay = p[3],
                clumsy = p[6],
                x = p[4],
                y = p[5],
                homeX = p[4],
                homeY = p[5],
                coach = coach,
                endless = not model,
            })
            local picks = {}
            for i, pick in pairs(coach and coach.picks or {}) do
                local s = c.plan.scenes[i]
                if not s.special and s.stop <= a.time then
                    local n = Coach.felt(a, pick)
                    picks[pick.choice] = (picks[pick.choice] or 0) + 1
                    -- Nobody plays without moving, so that player only checks the result.
                    if not model and p[2] ~= "still" then
                        rows[#rows + 1] = { pick.x, n > 0 and 1 or 0, pick.choice }
                    end
                end
            end
            results[#results + 1] = {
                mode = mode,
                player = p[1],
                ai = with,
                won = a.hp > 0,
                hits = hits,
                seconds = a.time - a.from,
                length = c.plan.finish - c.plan.start,
                grazes = a.score.grazes,
                picks = picks,
            }
        end
    end
end
print(J.encode({ rows = rows, results = results, card = card }))
