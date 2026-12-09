EnemyManager = {}
EnemyManager.__index = EnemyManager

local enemyfile = require("src.game.entities.enemy_file")
local ai = require("src.game.ai.move_table")

function EnemyManager:new (screen_x_size, screen_y_size)
    local obj = {
        screen_x = screen_x_size,
        screen_y = screen_y_size,

        player_size = 12,

        enemys = {},

        speed = 300,
        movement = "straight",
        size = 12
    }

    setmetatable(obj, self)
    return obj
end

function EnemyManager:add ()
    local new_enemy = enemyfile.Enemy:new(self.screen_x, self.screen_y)

    table.insert(self.enemys, new_enemy)
    self:update_status()
    
end

function EnemyManager:del ()
    table.remove(self.enemys, 1)
end

function EnemyManager:update_status (speed, size)
    if next(self.enemys) == nil then
        return
    end

    self.speed = speed or self.speed
    self.size = size or self.size

    for i = 1, #self.enemys do
        self.enemys[i]:update_status(
            self.speed, self.size
        )
    end

end

function EnemyManager:update_pos (dt, player_x, player_y)
    if next(self.enemys) == nil then
        return false
    end

    local move = ai[self.movement]
    if not (move) then
        print("Error : Unknown movement pattern")
        return false
    end

    local hit = false
    local en_x, en_y = 0, 0
    local distance = 0.0

    for i = 1, #self.enemys do
        local nvx, nvy = move(self.enemys[i], self.screen_x, self.screen_y)
        en_x, en_y = self.enemys[i]:update_pos(dt, nvx, nvy)
        distance = math.sqrt((en_x - player_x)^2 + (en_y - player_y)^2)

        if not (hit) and (distance < (self.player_size + self.size)) then
            hit = true
        end
    end

    return hit
end

function EnemyManager:draw()
    for _, instance in ipairs(self.enemys) do
        instance:draw()
    end
end

return {
    EnemyManager = EnemyManager
}