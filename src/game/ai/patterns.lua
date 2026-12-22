local seek = require("ai.seek").seek
local patterns = {}

local function velocity(dx, dy, speed)
    local d = math.sqrt(dx*dx + dy*dy)
    if d < 0.00001 then return 0, 0 end
    return dx/d*speed, dy/d*speed
end

function patterns.wander(e, c)
    local angle = e.phase + 2.4 * math.sin(c.time * 1.6 + e.phase)
    return math.cos(angle)*e.max_speed, math.sin(angle)*e.max_speed
end

function patterns.pursuit(e, c)
    local p = c.player
    local dx, dy = p.x-e.x, p.y-e.y
    local lead = math.min(0.45, math.sqrt(dx*dx+dy*dy)/math.max(1,e.max_speed))
    return velocity(dx+p.vx*lead, dy+p.vy*lead, e.max_speed)
end

function patterns.evade(e, c)
    local best, dx, dy = 150*150
    for _, other in ipairs(c.enemies) do
        if other ~= e then
            local x = e.x-other.x-other.vx*0.25
            local y = e.y-other.y-other.vy*0.25
            local d = x*x+y*y
            if d < best then best, dx, dy = d, x, y end
        end
    end
    if not dx then return patterns.wander(e,c) end
    if best == 0 then return patterns.explode(e,c) end
    return velocity(dx,dy,e.max_speed)
end

local function flock(e,c,mode)
    local x,y,count = 0,0,0
    local radius = mode == "separation" and 100 or 250
    for _, other in ipairs(c.enemies) do
        local dx,dy = other.x-e.x,other.y-e.y
        local d = dx*dx+dy*dy
        if other ~= e and d < radius*radius then
            count = count+1
            if mode == "alignment" then
                x,y = x+other.vx,y+other.vy
            elseif mode == "cohesion" then
                x,y = x+dx,y+dy
            elseif d > 0 then
                x,y = x-dx/d,y-dy/d
            else
                x,y = x+math.cos(e.phase),y+math.sin(e.phase)
            end
        end
    end
    if count == 0 then return velocity(e.vx,e.vy,e.max_speed) end
    local speed = e.max_speed
    if mode == "cohesion" then speed = math.min(speed, 2*math.sqrt(x*x+y*y)/count) end
    return velocity(x,y,speed)
end

for _,mode in ipairs({"alignment","cohesion","separation"}) do
    local name = mode
    patterns[name] = function(e,c) return flock(e,c,name) end
end

function patterns.explode(e,c)
    local angle = e.burst_angle or e.phase
    return math.cos(angle)*e.max_speed, math.sin(angle)*e.max_speed
end

function patterns.obstacle_avoidance(e,c)
    local vx,vy = seek(e,c)
    for _,o in ipairs(c.obstacles) do
        local dx,dy = o.x-e.x,o.y-e.y
        local dist = math.sqrt(dx*dx+dy*dy)
        local clearance = o.radius+e.size
        if dist < clearance then
            if dist == 0 then return e.max_speed,0 end
            return velocity(-dx,-dy,e.max_speed)
        end
        if dist < clearance+90 and dx*vx+dy*vy > 0 then
            local side = dx*vy-dy*vx >= 0 and 1 or -1
            return velocity(-side*dy,side*dx,e.max_speed)
        end
    end
    return vx,vy
end

return patterns
