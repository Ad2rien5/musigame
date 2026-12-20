-- Keep the existing down-right direction at a constant configured speed.
local function straight(enemy, context)
    local component = enemy.max_speed / math.sqrt(2)
    return component, component
end

return {
    straight = straight
}
