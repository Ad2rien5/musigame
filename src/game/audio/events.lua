local json = require("vendor.json")
local ai = require("ai.move_table")
local patterns = {ai=true,burst=true,spiral=true,laser=true,rain=true,
    wall=true,crossfire=true,ring=true}
local Events = {}
Events.__index = Events

local function within(n,lo,hi)
    return type(n) == "number" and n >= lo and n <= hi
end

function Events.new(list,duration)
    if type(list) == "string" then list = json.decode(list) end
    assert(type(list) == "table" and #list > 0, "Empty chart")
    local last = 0
    for _,event in ipairs(list) do
        local p = event.parameters
        assert(within(event.time,last,duration), "Invalid event time")
        assert(ai[event.type] or event.type == "bass_explosion", "Unknown movement")
        assert(within(event.intensity,0,1), "Invalid intensity")
        assert(p and within(p.bullet_count,1,64) and p.bullet_count%1 == 0
            and within(p.speed,1,600), "Invalid wave parameters")
        assert(event.pattern == nil or patterns[event.pattern], "Invalid pattern")
        assert(within(event.duration or 4,0.1,30), "Invalid duration")
        assert(within(event.warning or 0.6,0,5), "Invalid warning")
        assert(within(event.direction or 0,-100,100), "Invalid direction")
        last = event.time
    end
    return setmetatable({list=list,index=1},Events)
end

function Events:advance(seconds,fire)
    while self.list[self.index] and self.list[self.index].time <= seconds do
        fire(self.list[self.index])
        self.index = self.index+1
    end
end

function Events.wave(manager,event,player)
    local p = event.parameters
    manager.enemys = {}
    manager.movement = event.type == "bass_explosion" and "explode" or event.type
    manager:update_status(p.speed,8)
    local x,y = manager.screen_x/2,manager.screen_y/2
    if (player.x-x)^2+(player.y-y)^2 < 180^2 then x = x/2 end
    for i=1,p.bullet_count do
        local enemy = manager:add()
        local a = 2*math.pi*(i-1)/p.bullet_count
        enemy.burst_angle = a
        if manager.movement == "explode" then
            enemy.x,enemy.y = x+24*math.cos(a),y+24*math.sin(a)
        elseif (player.x-enemy.x)^2+(player.y-enemy.y)^2 < 110^2 then
            enemy.x = (enemy.x+manager.screen_x/2)%manager.screen_x
        end
    end
end

return Events
