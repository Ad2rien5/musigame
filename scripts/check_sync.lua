-- Test scheduled danger rather than spawn times. Targets are locked at warning.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local function bytes(path)
    local f = assert(io.open(path))
    local d = f:read("*a")
    f:close()
    return d
end
local model = assert(require("music_run.risk").decode(bytes(arg[1])))
local total, correct, n, peak, locks = 0, 0, 0, 0, 0
local frames, quiet, duplicates, groups, external = 0, 0, 0, 0, 0
local limits = require("music_run.balance")
for index = 2, #arg do
    local c = M.compile(J.decode(bytes(arg[index])), nil, arg[index])
    local a = M.new(c, c.plan.start, c.duration, false, nil, model)
    a.immune = c.duration + 1
    if c.plan.grid then
        n = n + 1
    end
    if c.beatModel then
        external = external + 1
    end
    local previous
    local seen = {}
    for i = 1, math.ceil((a.finish - a.from) * 60) do
        M.update(a, a.from + i / 60, math.cos(i * 0.026), math.sin(i * 0.027))
        local live, active = 0, 0
        for _, e in ipairs(a.active) do
            if a.time >= e.time then
                live = live + #(e.shots or {})
                if not e.held and (e.motion ~= "Freeze" or a.time >= e.impactTime) then
                    active = active + 1
                end
            end
            if not seen[e] and not e.held and a.time >= e.impactTime then
                seen[e] = true
                groups = groups + 1
                if previous == e.kind then
                    duplicates = duplicates + 1
                end
                previous = e.kind
                for _, b in ipairs(e.shots or {}) do
                    assert(b.speed <= (e.target and limits.aimed or limits.speed) + 0.001)
                end
                local h = M.shape(c, e, e.impactTime)
                if e.target then
                    assert(M.danger(e.kind, h, e.target.x, e.target.y, 4))
                    locks = locks + 1
                elseif e.kind == "gate" then
                    assert(math.abs(h.x - 640) < 0.01)
                elseif e.kind == "ring" then
                    assert(math.abs(h.r - 370) < 0.01)
                elseif e.motion == "Freeze" then
                    assert(math.abs(h.shots[1].x - e.shots[1].x) < 0.01)
                end
                if c.plan.grid then
                    total = total + 1
                    for _, t in ipairs(c.beats) do
                        if math.abs(a.time - t) <= 0.05 then
                            correct = correct + 1
                            break
                        end
                    end
                end
            end
        end
        frames = frames + 1
        if active == 0 then
            quiet = quiet + 1
        end
        assert(active <= 2 and live <= limits.caps[c.plan.profile.difficulty])
        peak = math.max(live, peak)
    end
    print(index, c.plan.profile.boss, c.plan.profile.difficulty, a.finish - a.from, total, correct)
end
print(
    "External grids, idle frame share, consecutive repeats",
    external,
    quiet / math.max(frames, 1),
    duplicates / math.max(groups, 1)
)
print("Songs, impacts, within 50 ms, max live, locked targets", n, total, correct, peak, locks)
assert(total > 0 and correct / total >= 0.9)
