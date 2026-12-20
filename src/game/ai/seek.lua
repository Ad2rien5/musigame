local function seek(enemy, context)
    local dx = context.player.x - enemy.x
    local dy = context.player.y - enemy.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance == 0 then return 0, 0 end

    local speed = enemy.max_speed
    -- Stop at the target rather than overshooting it on a long frame.
    if context.dt > 0 then speed = math.min(speed, distance / context.dt) end
    return dx / distance * speed, dy / distance * speed
end

return {seek = seek}
