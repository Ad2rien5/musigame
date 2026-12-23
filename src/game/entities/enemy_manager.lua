EnemyManager = {}
EnemyManager.__index = EnemyManager

local enemyfile = require("entities.enemy_file")
local ai = require("ai.move_table")

function EnemyManager:new (screen_x_size, screen_y_size)
    local obj = {
        screen_x = screen_x_size,
        screen_y = screen_y_size,

        player_size = 12,

        enemys = {},
        time = 0,
        obstacles = {
            {x = screen_x_size*0.3, y = screen_y_size/2, radius = 65},
            {x = screen_x_size*0.7, y = screen_y_size/2, radius = 65}
        },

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
    new_enemy:update_status(self.speed, self.size)
    new_enemy.phase = math.random()*2*math.pi
    return new_enemy
end

function EnemyManager:del ()
    table.remove(self.enemys, 1)
end

function EnemyManager:update_status (speed, size)
    self.speed = speed or self.speed
    self.size = size or self.size

    for i = 1, #self.enemys do
        self.enemys[i]:update_status(
            self.speed, self.size
        )
    end

end

function EnemyManager:update_pos (dt, player_x, player_y, motionDt)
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

    local vx, vy = 0, 0
    if self.last_x and dt > 0 then
        vx, vy = (player_x-self.last_x)/dt, (player_y-self.last_y)/dt
    end
    self.last_x, self.last_y = player_x, player_y
    self.time = self.time + math.max(0,dt)
    local context = {
        time = self.time,
        obstacles = self.obstacles,
        dt = dt,
        screen_x = self.screen_x,
        screen_y = self.screen_y,
        player = {x = player_x, y = player_y, radius = self.player_size, vx = vx, vy = vy},
        enemies = self.enemys
    }

    -- Calculate every velocity before moving anyone so group behaviours all
    -- read the same world state. AI functions must not mutate this context.
    local velocities = self.velocities or {}
    self.velocities = velocities
    for i = 1, #self.enemys do
        local vx, vy = move(self.enemys[i], context)
        velocities[i] = velocities[i] or {}
        velocities[i].vx, velocities[i].vy = vx, vy
    end

    for i = 1, #self.enemys do
        local velocity = velocities[i]
        en_x, en_y = self.enemys[i]:update_pos(motionDt or dt, velocity.vx, velocity.vy)
        distance = math.sqrt((en_x - player_x)^2 + (en_y - player_y)^2)

        if not (hit) and (distance < (self.player_size + self.enemys[i].size)) then
            hit = true
        end
    end

    return hit
end

function EnemyManager:draw()
    if self.movement == "obstacle_avoidance" then
        love.graphics.setColor(0.33,0.42,0.65)
        for _,o in ipairs(self.obstacles) do love.graphics.circle("line",o.x,o.y,o.radius) end
    end
    for _, instance in ipairs(self.enemys) do
        instance:draw()
    end
end

return {
    EnemyManager = EnemyManager
}