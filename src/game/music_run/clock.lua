-- The clock of the world. The sound card tells the time in steps of about 10 ms, and a world
-- that follows these steps shakes. This clock runs on with every picture and only leans
-- toward the sound, so shots move evenly and still land on the beat.
local C = {}
-- Further away than `jump` seconds is a new place in the song. `pull` is the share of the
-- difference that goes away per second.
C.jump, C.pull = 0.08, 5

function C.new()
    return {}
end

--- The time of this picture. `heard` is the time of the sound, `dt` the time since the last
-- picture and `speed` how fast the song plays.
function C.step(k, heard, dt, speed)
    speed = speed or 1
    if not k.time or math.abs(heard - k.time) > C.jump then
        k.time = heard
        return heard
    end
    -- The screen shows pictures at an even pace, but the game starts to work on them a little
    -- earlier or later. A picture that is really late still counts in full.
    local even = k.even or dt
    k.even = math.abs(dt - even) < 0.45 * even and even + 0.06 * (dt - even) or dt
    local run = k.even * speed
    local want = k.time + run
    -- The sound is up to one of its steps behind, so the clock aims for the middle.
    local off = heard - want
    k.off = (k.off or off) + (off - (k.off or off)) * math.min(1, 8 * dt)
    -- Never back, and never faster than half as much again.
    k.time = k.time + math.max(0, math.min(1.5 * run, run + k.off * math.min(1, C.pull * dt)))
    return k.time
end

return C
