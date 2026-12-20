local slowing_radius = 160

local function arrive(enemy, context)
    local dx = context.player.x - enemy.x
    local dy = context.player.y - enemy.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance == 0 then return 0, 0 end

    local speed = enemy.max_speed * math.min(1, distance / slowing_radius)
    if context.dt > 0 then speed = math.min(speed, distance / context.dt) end
    return dx / distance * speed, dy / distance * speed
end

return {arrive = arrive}
