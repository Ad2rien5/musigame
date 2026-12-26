local g = love.graphics
-- One shared particle system. It only watches the arena and never changes it.
local S = {}
local dust, last, arena, rescues, hit, traps, broken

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
        arena, rescues, hit, traps, broken = a, a.rescues or 0, hitAt, a.traps or 0, a.broken
        dust:reset()
    end
    dust:update(math.min(0.05, now - (last or now)))
    last = now
    if (a.rescues or 0) > rescues then
        burst(p.x, p.y, 90, 760, 0.35, 1, 0.85)
    end
    if hitAt and hitAt ~= hit then
        burst(p.x, p.y, 45, 420, 1, 0.3, 0.45)
    end
    if (a.traps or 0) > traps then
        burst(a.trapped.x, a.trapped.y, 80, 620, 0.35, 1, 0.85)
    end
    if a.broken and not broken then
        burst(640, 360, 220, 1100, 0.8, 0.7, 1)
    end
    rescues, hit, traps, broken = a.rescues or 0, hitAt, a.traps or 0, a.broken
    g.push("all")
    g.setBlendMode("add")
    g.setColor(1, 1, 1)
    g.draw(dust)
    g.pop()
end
return S
