local Player = {}
Player.__index = Player

function Player:new (screen_x_size, screen_y_size)
    local obj = {
        screen_x = screen_x_size,
        screen_y = screen_y_size,

        x = math.floor(screen_x_size / 2),
        y = math.floor(screen_y_size / 2),

        speed = 500,
        radius = 12, hitbox = 6,
        cooldown = 0, dashTime = 0, facingX = 1, facingY = 0,
        max_life = 100
    }

    obj.life = obj.max_life

    setmetatable(obj, self)

    return obj
end

local function direction()
    local down = love.keyboard.isDown
    local x = ((down("right") or down("d")) and 1 or 0) - ((down("left") or down("a")) and 1 or 0)
    local y = ((down("down") or down("s")) and 1 or 0) - ((down("up") or down("w")) and 1 or 0)
    local length = math.max(1,math.sqrt(x*x+y*y))
    return x/length,y/length
end

function Player:dash()
    if self.cooldown > 0 then return end
    local x,y = direction()
    if x == 0 and y == 0 then x,y = self.facingX,self.facingY end
    self.dashX,self.dashY = x,y
    self.cooldown,self.dashTime = 1.2,0.15
end

function Player:update(dt)
    local dx,dy = direction()
    if dx ~= 0 or dy ~= 0 then self.facingX,self.facingY = dx,dy end
    self.focus = love.keyboard.isDown("lshift") or love.keyboard.isDown("rshift")
    local burst = math.min(self.dashTime,dt)
    self.dashing = burst > 0
    self.dashTime = self.dashTime-burst
    self.cooldown = math.max(0,self.cooldown-dt)
    local walk = (dt-burst)*self.speed*(self.focus and 0.45 or 1)
    self.x = self.x + dx*walk + (self.dashX or 0)*(self.dashSpeed or 1000)*burst
    self.y = self.y + dy*walk + (self.dashY or 0)*(self.dashSpeed or 1000)*burst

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