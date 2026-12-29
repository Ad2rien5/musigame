local Machines = require("music_run.machines")
local Themes = require("music_run.themes")
-- What a scene sounds like, and the few ways a shot can leave a machine.
local V = {}
local cos, sin = math.cos, math.sin

--- The kind of a scene, read from its heat and its neighbours.
function V.style(scenes, i, climax)
    local s, before, after = scenes[i], scenes[i - 1], scenes[i + 1]
    local h = s.heat
    if s == climax or h > 0.66 then
        return { name = "chorus" }
    elseif before and after and before.heat > h + 0.15 and after.heat > h + 0.15 then
        return { name = "bridge" }
    elseif after and after.heat > h + 0.12 and i > 1 then
        return { name = "build" }
    end
    return { name = "verse" }
end

--- One shot. `late` lets it leave its source some time after the event.
function V.add(e, x, y, angle, speed, kind, late)
    local dx, dy = cos(angle), sin(angle)
    local far = late and speed * late.wait or 0
    e.shots[#e.shots + 1] = {
        x = x - dx * far,
        y = y - dy * far,
        dx = dx,
        dy = dy,
        speed = speed,
        kind = kind,
        from = late and late.clock,
        px = late and x,
        py = late and y,
    }
end

--- Shots spread evenly over an arc around a point.
function V.fan(e, x, y, r, from, span, n, speed, kind)
    for i = 0, n - 1 do
        local u = from + span * (i + 0.5) / n
        V.add(e, x + r * cos(u), y + r * sin(u), u, speed, kind)
    end
end

--- Where shots aimed at the player leave the machine.
function V.muzzle(q, p)
    local name = q.machine
    if name == "own" then
        -- Of two bodies the one farther away takes aim.
        local x, y = Themes.twin(q.voice)
        if x and (p.x - x) ^ 2 + (p.y - y) ^ 2 > (p.x - q.x) ^ 2 + (p.y - q.y) ^ 2 then
            return x, y
        end
        return q.x, q.y
    end
    if name == "turntable" then
        local u = (math.atan2 or math.atan)(p.y - 360, p.x - 640)
        return 640 + Machines.disc * cos(u), 360 + Machines.disc * sin(u)
    elseif name == "drumkit" then
        local d = Machines.drums.snare
        return d[1], d[2] + d[3]
    elseif name == "strings" then
        return p.x < 640 and 1208 or 72, Machines.strings[1 + 2 * q.step % 6]
    elseif name == "lasers" then
        return Machines.lamps[p.x < 640 and 4 or 2], 88
    end
    return p.x < 640 and 928 or 352, 80
end

--- No shot may appear on top of the player. Runs while an event is alive.
function V.guard(a, e, clock)
    local shots, i = e.shots, e.born or 1
    while shots[i] and (shots[i].from or 0) <= clock do
        local b = shots[i]
        if (a.player.x - (b.px or b.x)) ^ 2 + (a.player.y - (b.py or b.y)) ^ 2 < 85 ^ 2 then
            b.out, b.gone, e.projectedFrom = -1, true, nil
        end
        i = i + 1
    end
    e.born = i
end

return V
