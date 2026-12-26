-- Check first visible frames against the extracted beat grid at 60 Hz.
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
local total, correct, n, peak = 0, 0, 0, 0
for index = 2, #arg do
    local c = M.prepare(J.decode(bytes(arg[index])))
    c.barrage = true
    if c.confidence > 0.18 and #c.beats >= 4 then
        n = n + 1
        local a = M.new(c, c.selectedStart, c.duration, false, nil, model)
        a.immune = c.duration + 1
        local seen = {}
        for i = 1, 3600 do
            M.update(a, a.from + i / 60, math.cos(i * 0.026), math.sin(i * 0.027))
            local live = 0
            for _, e in ipairs(a.active) do
                if a.time >= e.time then
                    live = live + #(e.shots or {})
                    if not seen[e] then
                        seen[e] = true
                        total = total + 1
                        local expected = e.beat and c.beats[e.beat]
                        if not expected then
                            for _, t in ipairs(c.beats) do
                                if math.abs(t - e.time) < 0.001 then
                                    expected = t
                                    break
                                end
                            end
                        end
                        if expected and math.abs(expected - a.time) <= 0.05 then
                            correct = correct + 1
                        end
                    end
                end
            end
            peak = math.max(live, peak)
        end
        print(index, c.bpm, total, correct, peak)
    end
end
print("Songs, launches, within 50 ms, max live", n, total, correct, peak)
assert(total > 0 and correct / total >= 0.9)
