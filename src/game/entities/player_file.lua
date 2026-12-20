Player = {}
Player.__index = Player

function Player:new (screen_x_size, screen_y_size)
    local obj = {
        screen_x = screen_x_size,
        screen_y = screen_y_size,

        x = math.floor(screen_x_size / 2),
        y = math.floor(screen_y_size / 2),

        speed = 500,
        radius = 12,
        max_life = 100
    }

    obj.life = obj.max_life

    setmetatable(obj, self)

    return obj
end

function Player:update (dt)
    local dx, dy = 0, 0
    if love.keyboard.isDown("left") then dx = dx - 1 end
    if love.keyboard.isDown("right") then dx = dx + 1 end
    if love.keyboard.isDown("up") then dy = dy - 1 end
    if love.keyboard.isDown("down") then dy = dy + 1 end

    local length = math.sqrt(dx * dx + dy * dy)
    if length > 0 then
        self.x = self.x + dx / length * self.speed * dt
        self.y = self.y + dy / length * self.speed * dt
    end

    self.y = math.max(self.radius, self.y)
    self.y = math.min(self.screen_y - self.radius, self.y)
    self.x = math.max(self.radius, self.x)
    self.x = math.min(self.screen_x - self.radius, self.x)
end

function Player:hit (damage)
    self.life = self.life - math.floor(damage)

    if self.life <= 0 then
        self.life = 0
        return true
    end
    return false
end

return {
    Player = Player
}