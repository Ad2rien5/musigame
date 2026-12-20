--- CONFIG ---
local screen_x_size = 1280
local screen_y_size = 720

--- PLAYER ---
local player_file = require("entities.player_file")
local player = player_file.Player:new(screen_x_size, screen_y_size)
local invu_timer = 4

--- ENEMY ---
local enemy_manager_file = require("entities.enemy_manager")
local enemysManager = enemy_manager_file.EnemyManager:new(
    screen_x_size, screen_y_size
)
enemysManager.player_size = player.radius
local movement_keys = {
    ["1"] = "straight",
    ["2"] = "seek",
    ["3"] = "flee",
    ["4"] = "arrive"
}

--- FRONT ---
local GameOver = require("front.game_over")
local HealthBar = require("front.health_bar")

--- TEMPO ---
local spawntimer = 0
local despawntimer = 0
--- TEMPO ---


enemysManager:add()

function love.load()
    love.window.setMode(screen_x_size, screen_y_size)
end

function love.update(dt)
    if GameOver.active then
        return
    end
    
    invu_timer = invu_timer + dt

    player:update(dt)
    local hit = enemysManager:update_pos(dt, player.x, player.y)
    if hit and invu_timer >= 3 then
        invu_timer = 0

        if player:hit(enemysManager.size) then
            GameOver.active = true
            return
        end
    end

    --- TEMPO ---
    spawntimer = spawntimer + dt
    despawntimer = despawntimer + dt
    if spawntimer > 3 then
        enemysManager:add()
        spawntimer = 0
    end
    if despawntimer > 5 then
        enemysManager:del()
        despawntimer = 0
    end
    --- TEMPO ---
end


function love.draw()
    --- Player ---
    if invu_timer < 3 then
        love.graphics.setColor(0.2, 0.2, 1)
    else
        love.graphics.setColor(1, 0.2, 0.2)
    end
    love.graphics.circle(
        "fill",
        player.x,
        player.y,
        player.radius
    )

    --- Info ---
    HealthBar.draw(player.life, player.max_life)

    --- Enemy ---
    enemysManager:draw()

    love.graphics.setColor(1, 1, 1)
    love.graphics.print(
        "Movement: " .. enemysManager.movement .. " | 1 Straight  2 Seek  3 Flee  4 Arrive",
        16, 64
    )

    --- GameOver ---
    if GameOver.active then
        GameOver.draw()
    end
end

function love.mousepressed(mx, my, button)
    --- GameOver ---
    GameOver.mousepressed(mx, my, button)    
end

function love.keypressed(key)
    if GameOver.active then return end
    local movement = movement_keys[key]
    if movement then enemysManager.movement = movement end
end
