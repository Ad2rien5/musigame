package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local H = require("music_run.hunters")
local f = { energy = {}, bass = {}, kick = {}, pitch = {}, snare = {}, onset = {} }
for i = 1, 301 do
    f.energy[i], f.bass[i], f.kick[i], f.pitch[i], f.snare[i], f.onset[i] =
        0.6, 0.5, i % 10 == 1 and 1 or 0, 0.5, 0.5, 0.4
end
local beats = { 0, 0.6, 1.2, 1.8, 2.4, 2.8, 3.2, 3.6, 4, 4.4, 4.8, 5.2, 5.6, 6, 6.4, 6.8, 7.2, 7.6, 8 }
local c = M.prepare({
    duration = 12,
    fps = 25,
    confidence = 0.8,
    beats = beats,
    downbeats = { 2.4, 6.4 },
    features = f,
    gameplayEvents = { { time = 2.32, kind = "gate", phrase = 1 }, { time = 6.3, kind = "ring", phrase = 2 } },
})
assert(M.value(c, "tempo", 4) > M.value(c, "tempo", 1.9))
for _, fps in ipairs({ 30, 60, 144 }) do
    local a = M.new(c, 0, 12)
    assert(a.memory.events[1].time == 2.4 and a.memory.events[2].time == 6.4)
    assert(c.gameplayEvents[1].time == 2.32)
    M.update(a, 0.3, 0, 0)
    local start = a.scout.x
    M.update(a, 1, 1, 0)
    assert(a.scout.x ~= start)
    for _, kind in ipairs({ "hunter", "echo", "swarm", "sentinel", "intercept", "orbit" }) do
        local e = H.launch(a, { time = 2 }, kind, 5, M.value)
        local h = M.shape(c, e, 2.25)
        local b = h.shots[1]
        assert(M.danger(kind, h, b.x, b.y, 7))
        a.player.x = a.player.x - 10
        assert(M.shape(c, e, 2.25).shots[1].x == b.x)
        assert(#h.shots >= 1 and e.life <= 2)
    end
    a.immune = 30
    for i = fps + 1, 12 * fps do
        M.update(a, i / fps, math.cos(i / fps), math.sin(i / fps))
        for _, e in ipairs(a.active) do
            assert(e.time == 2.4 or e.time == 6.4)
        end
    end
    assert(a.time == 12 and a.level == 5)
end
print("PASS: hunter paths, pursuit, tempo, beat timing and target locks")
