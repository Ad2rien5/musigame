-- Measure when shots become visible against the attacks of their own stem.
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
local births, onStem, strong, answered = 0, 0, 0, 0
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
    local seen, spawned = {}, {}
    local function heard(key, t)
        return math.max(M.value(c, key, t - 0.04), M.value(c, key, t), M.value(c, key, t + 0.04))
    end
    for i = 1, math.ceil((a.finish - a.from) * 60) do
        M.update(a, a.from + i / 60, math.cos(i * 0.026), math.sin(i * 0.027))
        local live, active = 0, 0
        for _, e in ipairs(a.active) do
            if a.time >= e.time and e.stem then
                if not seen[e] then
                    seen[e] = true
                    births = births + 1
                    spawned[#spawned + 1] = a.time
                    -- A visible birth must coincide with sound in the same stem.
                    if e.kind == "nova" or heard(e.stem == "keys" and "other" or e.stem, a.time) > 0.2 then
                        onStem = onStem + 1
                    end
                end
            elseif a.time >= e.time then
                if not e.held and (e.motion ~= "Freeze" or a.time >= e.impactTime) then
                    active = active + 1
                end
            end
            if not e.stem and not seen[e] and not e.held and a.time >= e.impactTime then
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
        live = require("music_run.orchestra").live(a, a.time, M.value)
        assert(active <= 2 and live <= 1.2 * limits.caps[c.plan.profile.difficulty])
        peak = math.max(live, peak)
    end
    for _, t in ipairs(c.plan.beats) do
        if t > a.from + 2 and t < a.finish and math.max(heard("kick", t), heard("snare", t)) > 0.4 then
            strong = strong + 1
            for _, at in ipairs(spawned) do
                if math.abs(at - t) <= 0.05 then
                    answered = answered + 1
                    break
                end
            end
        end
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
print("Volleys, born on their stem, strong beats, strong beats with a volley", births, onStem, strong, answered)
assert(births > 0 and onStem / births >= 0.9 and answered / math.max(1, strong) >= 0.7)
