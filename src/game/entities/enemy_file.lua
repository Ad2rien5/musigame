local Enemy = {}
Enemy.__index = Enemy

function Enemy:new (screen_x_size, screen_y_size)
    local obj = {
        screen_x = screen_x_size,
        screen_y = screen_y_size,

        x = 0,
        y = 0,

        vx = math.random(-8, 8),
        vy = math.random(-8, 8),

        max_speed = 300,
        size = 12
    }
    local spawn_rng = math.random(1, 4)
    if spawn_rng == 1 then
        obj.x = math.random(0, screen_x_size)
        obj.y = 0
    elseif spawn_rng == 2 then
        obj.x = 0
        obj.y = math.random(0, screen_y_size)
    elseif spawn_rng == 3 then
        obj.x = screen_x_size
        obj.y = math.random(0, screen_y_size)
    else
        obj.x = math.random(0, screen_x_size)
        obj.y = screen_y_size
    end

    setmetatable(obj, self)
    return obj
end

function Enemy:update_pos (dt, vx, vy)
    if dt <= 0 then
        return self.x, self.y
    end

    -- AI returns velocity in pixels per second, not a per-frame increment.
    self.vx = vx
    self.vy = vy

    local current_speed = math.sqrt(self.vx * self.vx + self.vy * self.vy)

    if current_speed > self.max_speed then
        local ratio = self.max_speed / current_speed
        self.vx = self.vx * ratio
        self.vy = self.vy * ratio
    end

    self.x = self.x + self.vx * dt
    self.y = self.y + self.vy * dt
    if not self.noWrap then
        self.x = self.x % self.screen_x
        self.y = self.y % self.screen_y
    end

    return self.x, self.y
end

function Enemy:update_status (speed, size)
    self.max_speed = speed
    self.size = size
end

function Enemy:draw()
    love.graphics.setColor(0, 0.8, 0.2)

    love.graphics.circle(
        "fill",
        self.x,
        self.y,
        self.size
    )
end

return {
    Enemy = Enemy
}