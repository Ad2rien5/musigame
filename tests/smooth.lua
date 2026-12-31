-- The world moves evenly although the sound card tells the time in steps, and nothing the
-- game does in one picture takes long enough to be seen.
package.path = "./src/game/?.lua;" .. package.path
local Clock = require("music_run.clock")

--- Play a sound that tells its time in steps of `block` seconds. Returns the largest
-- distance from the real time and the largest and smallest step of the world.
local function play(block, speed, frame, change)
    local k, real, last = Clock.new(), 0, nil
    local off, least, most = 0, 1, 0
    for i = 1, 1800 do
        local dt = frame * (1 + 0.08 * math.sin(i * 7.3))
        local pace = change and i > 900 and 0.7 or speed
        real = real + dt * pace
        local now = Clock.step(k, math.floor(real / block) * block, dt, pace)
        if last then
            assert(now >= last, "the clock went back")
            if i > 60 then
                off = math.max(off, math.abs(now - real))
                least, most =
                    math.min(least, (now - last) / dt / pace), math.max(most, (now - last) / dt / pace)
            end
        end
        last = now
    end
    return off, least, most
end
for _, block in ipairs({ 0.0107, 0.0213 }) do
    for _, frame in ipairs({ 1 / 60, 1 / 120, 1 / 30 }) do
        for _, speed in ipairs({ 1, 0.7 }) do
            local off, least, most = play(block, speed, frame)
            assert(off < block + 0.006, "the clock leaves the sound: " .. off)
            assert(least > 0.85 and most < 1.15, string.format("it shakes: %.2f to %.2f", least, most))
        end
    end
end
assert(play(0.0107, 1, 1 / 60, true) < 0.03, "a new speed is not followed")
-- A jump in the song is a jump at once, in both directions.
local k = Clock.new()
Clock.step(k, 5, 0.016)
assert(Clock.step(k, 42, 0.016) == 42 and Clock.step(k, 3, 0.016) == 3)
-- Three hundred milliseconds in which the sound stands still do not carry the world away.
for _ = 1, 18 do
    k.last = Clock.step(k, 3, 1 / 60)
end
assert(k.last - 3 <= Clock.jump + 0.02, "the world runs away from a sound that hangs")
print("PASS: the clock runs evenly and stays with the sound")
