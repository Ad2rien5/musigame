-- The machine sings along: strokes leave with the syllables, long notes become long lines,
-- breaths stay empty, and a song without a voice has none of it.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Attacks = require("music_run.attacks")
local Voice = require("music_run.voice")

-- Four short syllables, a held note, a breath, and one more.
local fps, x, pitch = 25, {}, {}
for i = 1, 200 do
    x[i], pitch[i] = 0.02, 0.5
end
local function sung(from, to, high)
    for i = 1 + math.floor(from * fps + 0.5), math.floor(to * fps + 0.5) do
        x[i], pitch[i] = 0.7, high
    end
end
for k = 0, 3 do
    sung(1 + 0.4 * k, 1.24 + 0.4 * k, 0.2)
end
sung(2.6, 4, 0.9)
sung(5, 5.2, 0.4)
local c = { fps = fps, features = { vocals = x, pitch = pitch } }
local r = Voice.read(c)
assert(#r.notes == 6 and #r.lines == 2, #r.notes .. " " .. #r.lines)
for k = 0, 3 do
    assert(math.abs(r.notes[k + 1].time - (1 + 0.4 * k)) < 0.05)
end
assert(r.notes[5].stop - r.notes[5].time >= Voice.held and r.notes[5].pitch > 0.8)
assert(r.notes[1].stop - r.notes[1].time < Voice.held)
local share = Voice.share(c, 1, 4)
assert(share > 0.7 and Voice.share(c, 6, 8) == 0)
assert(#Voice.read({ basic = true, fps = fps, features = c.features }).notes == 0, "an estimate cannot hear a voice")

local function load(id, mode)
    local pipe = io.popen("ls src/game/assets/mr-" .. id .. "*.json")
    local name = pipe:read("*l")
    pipe:close()
    local f = assert(io.open(name))
    local song = J.decode(f:read("*a"))
    f:close()
    song.mode = mode
    return M.compile(song)
end
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local song = load("94cfd2", mode)
    local lines, all, known = 0, 0, {}
    for _, n in ipairs(Voice.read(song).notes) do
        known[n] = true
    end
    for _, s in ipairs(song.plan.scenes) do
        all = all + (s.sung and 1 or 0)
        -- Who leads is settled for the whole scene.
        assert(not s.sung or s.theme and (s.style.name == "chorus") == (s.sung == "held"))
    end
    for _, q in ipairs(song.plan.events) do
        if q.shot == "sung" then
            lines = lines + 1
            assert(q.scene.sung and q.time == q.notes[1].time)
            local a = M.new(song, math.max(song.plan.start, q.time - 1), song.duration)
            local e = Attacks.make(a, q, M.value)[1]
            assert(#e.shots >= #q.notes)
            local starts = {}
            for _, b in ipairs(e.shots) do
                starts[#starts + 1] = b.from or e.origin
            end
            for _, n in ipairs(q.notes) do
                assert(known[n])
                local at, near = M.value(song, "flowClock", n.time), 9
                for _, t in ipairs(starts) do
                    near = math.min(near, math.abs(t - at))
                end
                assert(near < 0.01, "a syllable without a shot")
            end
        end
    end
    assert(all >= 3 and lines > 15, mode .. " hardly sings: " .. all .. " " .. lines)
    -- The chorus sends the same figure whenever it returns, up to the last time.
    local first
    for _, s in ipairs(song.plan.scenes) do
        if s.theme == "chorus" or s.theme == "duet" then
            first = first or s.phrase
            assert(s.phrase == first, "the figure of the chorus changed")
        end
    end
    -- And a verse in front of it plays one wave of it.
    local hints = 0
    for _, q in ipairs(song.plan.events) do
        hints = hints + (q.hint and 1 or 0)
    end
    assert(hints > 0)
end
for _, s in ipairs(load("2d3b46", "normal").plan.scenes) do
    assert(not s.sung, "a song without a voice sings")
end
print("PASS voice: the machine sings the song")
