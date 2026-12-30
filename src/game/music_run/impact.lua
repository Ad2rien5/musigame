-- Where the shots of a wave are at a moment of the song. All of them travel on the shared
-- clock, so a wave is a list of fixed rays and one distance.
local I = {}
local atan = math.atan2 or math.atan
function I.shape(c, e, t, v, forecast)
    local last = (#c.features.flowClock - 1) / c.fps
    local function at(u)
        return v(c, "flowClock", math.min(u, last)) + math.max(0, u - last)
    end
    local h = { distance = at(math.max(t, e.time)) - at(e.time), shots = {}, core = e.core }
    h.clock = v(c, "flowClock", t)
    -- Forecasts only need the rays, not thousands of temporary points.
    if forecast then
        if e.projectedFrom ~= e.shots then
            local rays = {}
            for i, b in ipairs(e.shots) do
                rays[i] = {
                    x = b.x,
                    y = b.y,
                    dx = b.dx * b.speed,
                    dy = b.dy * b.speed,
                    out = b.out,
                    from = b.from,
                    bent = b.bent,
                    px = b.px,
                    py = b.py,
                    kind = b.kind,
                    angle = atan(b.dy, b.dx),
                }
            end
            e.projectedFrom, e.rays = e.shots, rays
        end
        h.shots = e.rays
        return h
    end
    for i, b in ipairs(e.shots) do
        local far = h.distance * b.speed
        h.shots[i] = { x = b.x + b.dx * far, y = b.y + b.dy * far, dx = b.dx, dy = b.dy, speed = b.speed }
    end
    return h
end
return I
