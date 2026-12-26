local g = love.graphics
-- One shared particle system. It only watches the arena and never changes it.
local S = {}
local dust, last, arena, picked, waves, hit

local function load()
    local image = g.newCanvas(16, 16)
    g.push("all")
    g.reset()
    g.setCanvas(image)
    g.circle("fill", 8, 8, 6)
    g.pop()
    dust = g.newParticleSystem(image, 600)
    dust:setParticleLifetime(0.25, 0.6)
    dust:setSpread(2 * math.pi)
    dust:setLinearDamping(3)
    dust:setSizes(0.7, 0.4, 0)
end

local function burst(x, y, count, speed, r, gr, b)
    dust:setPosition(x, y)
    dust:setSpeed(0.3 * speed, speed)
    dust:setColors(r, gr, b, 1, r, gr, b, 0)
    dust:emit(count)
end

function S.draw(a, hitAt)
    if not dust then
        load()
    end
    local now, p = love.timer.getTime(), a.player
    if arena ~= a then
        arena, picked, waves, hit = a, a.picked or 0, a.waves or 0, hitAt
        dust:reset()
    end
    dust:update(math.min(0.05, now - (last or now)))
    last = now
    if (a.picked or 0) > picked then
        burst(p.x, p.y, 5, 210, 0.35, 1, 0.85)
    end
    if (a.waves or 0) > waves then
        burst(p.x, p.y, 90, 760, 0.35, 1, 0.85)
    end
    if hitAt and hitAt ~= hit then
        burst(p.x, p.y, 45, 420, 1, 0.3, 0.45)
    end
    picked, waves, hit = a.picked or 0, a.waves or 0, hitAt
    g.push("all")
    g.setBlendMode("add")
    g.setColor(1, 1, 1)
    g.draw(dust)
    g.pop()
end
return S
