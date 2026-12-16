
local GameOver = {}

GameOver.active = false

local windowW = 300
local windowH = 180

function GameOver.show()
    GameOver.active = true
end

function GameOver.hide()
    GameOver.active = false
end

function GameOver.draw()

    if not GameOver.active then
        return
    end

    local screenW = love.graphics.getWidth()
    local screenH = love.graphics.getHeight()

    local x = (screenW - windowW) / 2
    local y = (screenH - windowH) / 2

    -- Fond sombre
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, screenW, screenH)

    -- Fenêtre
    love.graphics.setColor(0.15, 0.15, 0.15, 1)
    love.graphics.rectangle("fill", x, y, windowW, windowH)

    -- Bordure
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", x, y, windowW, windowH)

    -- Titre
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(
        "GAME OVER",
        x, y + 25, windowW, "center"
    )

    -- Bouton quitter
    love.graphics.setColor(0.8, 0.2, 0.2, 1)
    love.graphics.rectangle("fill", x + 30, y + 110, 100, 35)

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(
        "Quitter",
        x + 30, y + 119, 100, "center"
    )

    -- Bouton recommencer
    love.graphics.setColor(0.2, 0.7, 0.2, 1)
    love.graphics.rectangle("fill", x + 170, y + 110, 100, 35)

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(
        "Recommencer",
        x + 170, y + 119, 100, "center"
    )

    love.graphics.setColor(1, 1, 1, 1)
end

function GameOver.mousepressed(mx, my, button)

    if not GameOver.active or button ~= 1 then
        return
    end

    local screenW = love.graphics.getWidth()
    local screenH = love.graphics.getHeight()

    local x = (screenW - windowW) / 2
    local y = (screenH - windowH) / 2

    -- Quitter
    if mx >= x + 30 and mx <= x + 130
    and my >= y + 110 and my <= y + 145 then

        love.event.quit()
        return
    end

    -- Recommencer
    if mx >= x + 170 and mx <= x + 270
    and my >= y + 110 and my <= y + 145 then

        love.event.quit("restart")
        return
    end
end

return GameOver
