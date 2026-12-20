local HealthBar = {}

function HealthBar.draw(current, maximum)
    local ratio = maximum > 0 and math.max(0, math.min(1, current / maximum)) or 0
    local x, y, width, height = 16, 36, 220, 18

    love.graphics.push("all")
    love.graphics.setColor(0.15, 0.15, 0.18)
    love.graphics.rectangle("fill", x, y, width, height)

    if ratio <= 0.25 then
        love.graphics.setColor(0.9, 0.2, 0.2)
    elseif ratio <= 0.5 then
        love.graphics.setColor(0.95, 0.75, 0.2)
    else
        love.graphics.setColor(0.2, 0.8, 0.3)
    end
    love.graphics.rectangle("fill", x, y, width * ratio, height)

    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Health: " .. current .. " / " .. maximum, x, 16)
    love.graphics.pop()
end

return HealthBar
