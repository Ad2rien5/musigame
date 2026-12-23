-- Run from the repository root: lua tests/regression.lua
package.path = './src/game/?.lua;' .. package.path
local keys, draws = {}, {}
love = {
    keyboard = {isDown = function(key) return keys[key] or false end},
    graphics = {
        setColor = function() end,
        circle = function(mode, x, y, radius) draws.radius = radius end
    }
}
local function near(a, b) assert(math.abs(a - b) < 1e-8, a .. ' ~= ' .. b) end
local Player = require('entities.player_file').Player
local function travel(input, fps)
    keys = input
    local p = Player:new(10000, 10000)
    local x, y = p.x, p.y
    for _ = 1, fps do p:update(1 / fps) end
    return math.sqrt((p.x - x)^2 + (p.y - y)^2)
end
for _, fps in ipairs({30, 60, 144}) do
    near(travel({right = true}, fps), 500)
    near(travel({right = true, up = true}, fps), 500)
    near(travel({right = true, left = true, up = true, down = true}, fps), 0)
end
local p = Player:new(1280, 720)
keys = {left = true, up = true}; p:update(10)
assert(p.x == p.radius and p.y == p.radius)
keys = {right = true, down = true}; p:update(10)
assert(p.x == 1280 - p.radius and p.y == 720 - p.radius)
assert(not p:hit(12) and p.life == 88)
assert(p:hit(100) and p.life == 0)
print('PASS: movement speed, opposing keys, time steps, bounds and damage')

local EnemyManager = require('entities.enemy_manager').EnemyManager
-- A resized enemy must collide at the same radius used for rendering.
local manager = EnemyManager:new(1280, 720)
manager:add()
local enemy = manager.enemys[1]
enemy.x, enemy.y = 400, 300
for _, radius in ipairs({6, 12, 30}) do
    enemy:update_status(100, radius)
    enemy:draw()
    assert(draws.radius == radius, 'enemy rendering must use its current radius')
    local contact = manager.player_size + radius
    assert(manager:update_pos(0, 400 + contact - 0.1, 300))
    assert(not manager:update_pos(0, 400 + contact, 300))
    assert(not manager:update_pos(0, 400 + contact + 0.1, 300))
end
print('PASS: resized enemy rendering and collision boundaries')

-- Configuration must survive an empty arena and apply to later spawns.
manager = EnemyManager:new(1280, 720)
manager:update_status(100, 30)
assert(manager.speed == 100 and manager.size == 30, 'empty manager must retain settings')
manager:add()
assert(manager.enemys[1].max_speed == 100 and manager.enemys[1].size == 30)
manager:add()
manager:update_status(150, 20)
for _, instance in ipairs(manager.enemys) do
    assert(instance.max_speed == 150 and instance.size == 20)
end
manager:del(); manager:del()
assert(#manager.enemys == 0)
manager:update_status(0)
assert(manager.speed == 0 and manager.size == 20)
manager:update_status(nil, 8)
manager:update_status()
manager:add()
assert(manager.enemys[1].max_speed == 0 and manager.enemys[1].size == 8)
print('PASS: settings persist through empty arenas, partial updates and later spawns')

local Lab = require("front.lab")
local lab=Lab.new()
local modes={}
for i=1,12 do
    modes[lab.manager.movement]=true
    lab:update(0.01)
    lab:key("e")
end
for name in pairs(require("ai.move_table")) do assert(modes[name]) end
lab:key("3")
assert(lab.manager.movement=="flee")
lab:key("p")
local t=lab.manager.time
lab:update(1)
assert(lab.manager.time==t)
lab:key("p")
lab:key("t")
lab:update(1)
near(lab.manager.time-t,0.25)
lab:key("]")
lab:key("-")
assert(#lab.manager.enemys==15 and lab.manager.speed==275)
print("PASS: AI Lab modes, freeze, time scale, count and speed")
