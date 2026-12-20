-- Run from the repository root: lua tests/steering.lua
package.path = './src/game/?.lua;' .. package.path
local ai = require('ai.move_table')
local Manager = require('entities.enemy_manager').EnemyManager
local function near(a, b) assert(math.abs(a - b) < 1e-8, a .. ' ~= ' .. b) end
local enemy = {x = 0, y = 0, vx = 3, vy = 4, max_speed = 300}
local context = {dt = 1 / 60, player = {x = 300, y = 400}}
for _, name in ipairs({'seek', 'arrive', 'flee'}) do
    local vx, vy = ai[name](enemy, context)
    local sign = name == 'flee' and -1 or 1
    near(vx, sign * 180); near(vy, sign * 240)
    assert(enemy.x == 0 and enemy.y == 0 and enemy.vx == 3 and enemy.vy == 4)
    assert(context.player.x == 300 and context.player.y == 400)
    enemy.max_speed = 0
    vx, vy = ai[name](enemy, context); near(vx, 0); near(vy, 0)
    enemy.max_speed = 300
end
context.player = {x = 0, y = 0}
for _, name in ipairs({'seek', 'arrive'}) do
    local vx, vy = ai[name](enemy, context); near(vx, 0); near(vy, 0)
end
local vx, vy = ai.flee(enemy, context); near(vx, 300); near(vy, 0)
context.player = {x = 80, y = 0}
vx, vy = ai.arrive(enemy, context); near(vx, 150); near(vy, 0)
context.player.x = 40
vx = ai.arrive(enemy, context); near(vx, 75)
context.dt = 2
for _, name in ipairs({'seek', 'arrive'}) do
    vx, vy = ai[name](enemy, context); near(vx * context.dt, 40); near(vy, 0)
end
context.dt = 0
for _, name in ipairs({'seek', 'arrive', 'flee'}) do
    vx, vy = ai[name](enemy, context)
    assert(vx == vx and vy == vy and math.abs(vx) <= 300)
end
print('PASS: steering direction, speed, slowing, overlap, no mutation and overshoot limits')

local function simulate(name, fps, target)
    local manager = Manager:new(10000, 10000)
    manager.movement = name
    manager:add()
    local instance = manager.enemys[1]
    instance.x, instance.y = 1000, 1000
    for _ = 1, fps do manager:update_pos(1 / fps, target, 1000) end
    near(instance.y, 1000)
    return instance.x
end
for _, fps in ipairs({30, 60, 144}) do
    near(simulate('seek', fps, 1500), 1300)
    near(simulate('flee', fps, 1500), 700)
    near(simulate('seek', fps, 1100), 1100)
    local x = simulate('arrive', fps, 1100)
    assert(x > 1000 and x < 1100)
    -- Linear slowdown is integrated per update; allow one pixel of variation.
    assert(math.abs(x - simulate('arrive', 144, 1100)) < 1)
end
print('PASS: manager integration and 30/60/144 FPS steering checks')
