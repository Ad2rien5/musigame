local screen_x_size = 1280
local screen_y_size = 720

--- TEMPO ---
local spawntimer = 0
local despawntimer = 0
--- TEMPO ---

local player_file = require("src.game.entities.player_file")
local player = player_file.Player:new(screen_x_size, screen_y_size)
local invu_timer = 4

local enemy_manager_file = require("src.game.entities.enemy_manager")
local enemysManager = enemy_manager_file.EnemyManager:new(
    screen_x_size, screen_y_size
)
enemysManager:add()

function love.load()
    love.window.setMode(screen_x_size, screen_y_size)
end

function love.update(dt)
    
    if invu_timer < 3 then
        invu_timer = invu_timer + dt
    end

    player:update(dt)
    local hit = enemysManager:update_pos(dt, player.x, player.y)
    if hit and invu_timer >= 3 then
        if player:hit(enemysManager.size) then
            --TODO Game Over--
            invu_timer = 0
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
        12
    )

    --- Info ---
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Health: "..player.life)

    enemysManager:draw()
end