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

--- Take a shot out of the world, with every bend that still lies ahead of it.
function V.drop(b, clock)
    while b do
        b.out, b.gone, b = clock, true, b.heir
    end
end

--- No shot may appear on top of the player. Runs while an event is alive.
function V.guard(a, e, clock)
    local shots, i = e.shots, e.born or 1
    while shots[i] and (shots[i].from or 0) <= clock do
        local b = shots[i]
        if not b.bent and (a.player.x - (b.px or b.x)) ^ 2 + (a.player.y - (b.py or b.y)) ^ 2 < 85 ^ 2 then
            V.drop(b, -1)
            e.projectedFrom = nil
        end
        i = i + 1
    end
    e.born = i
end

return V
