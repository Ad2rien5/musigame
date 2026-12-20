local function flee(enemy, context)
    local dx = enemy.x - context.player.x
    local dy = enemy.y - context.player.y
    local distance = math.sqrt(dx * dx + dy * dy)
    -- Coincident positions have no away direction; use a deterministic escape.
    if distance == 0 then return enemy.max_speed, 0 end
    return dx / distance * enemy.max_speed, dy / distance * enemy.max_speed
end

return {flee = flee}
