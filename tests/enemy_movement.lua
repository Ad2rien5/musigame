-- Run from the repository root: lua tests/enemy_movement.lua
package.path = './src/game/?.lua;' .. package.path
local Enemy = require('entities.enemy_file').Enemy
local Manager = require('entities.enemy_manager').EnemyManager
local ai = require('ai.move_table')
local function near(a, b) assert(math.abs(a - b) < 1e-8, a .. ' ~= ' .. b) end

-- Equal elapsed time must give equal movement, even with irregular frames.
local function travel(steps)
    local manager = Manager:new(10000, 10000)
    manager:add()
    local enemy = manager.enemys[1]
    enemy.x, enemy.y, enemy.vx, enemy.vy = 100, 100, 0, 0
    for _, dt in ipairs(steps) do manager:update_pos(dt, 9000, 9000) end
    near(enemy.x, 100 + 300 / math.sqrt(2))
    near(enemy.y, 100 + 300 / math.sqrt(2))
    near(math.sqrt(enemy.vx^2 + enemy.vy^2), 300)
end
for _, fps in ipairs({30, 60, 144}) do
    local steps = {}
    for i = 1, fps do steps[i] = 1 / fps end
    travel(steps)
end
travel({0.01, 0.19, 0.3, 0.05, 0.45})
print('PASS: straight movement at 30/60/144 FPS and irregular time steps')

local enemy = Enemy:new(1280, 720)
enemy.x, enemy.y, enemy.vx, enemy.vy = 100, 100, 3, 4
enemy:update_pos(0, 100, 200)
assert(enemy.x == 100 and enemy.y == 100 and enemy.vx == 3 and enemy.vy == 4)
enemy:update_pos(1, 600, 800)
near(enemy.vx, 180); near(enemy.vy, 240)
near(enemy.x, 280); near(enemy.y, 340)
enemy:update_status(0, 12)
enemy:update_pos(1, 100, 200)
near(enemy.vx, 0); near(enemy.vy, 0)
near(enemy.x, 280); near(enemy.y, 340)
enemy:update_status(300, 12)
enemy.x, enemy.y = 1270, 5
enemy:update_pos(1, 20, -10)
near(enemy.x, 10); near(enemy.y, 715)
print('PASS: zero time, speed cap, stopped movement and wrapping')

-- All AI calls see the same pre-movement world, regardless of iteration order.
local manager = Manager:new(1280, 720)
manager:add(); manager:add()
manager.enemys[1].x, manager.enemys[1].y = 100, 100
manager.enemys[2].x, manager.enemys[2].y = 200, 200
local calls = 0
ai.test_context = function(current, context)
    calls = calls + 1
    assert(context.dt == 0.5)
    assert(context.screen_x == 1280 and context.screen_y == 720)
    assert(context.player.x == 600 and context.player.y == 400)
    assert(context.player.radius == manager.player_size)
    assert(context.enemies == manager.enemys)
    assert(context.enemies[1].x == 100 and context.enemies[2].x == 200)
    assert(current == context.enemies[calls])
    return 40, -20
end
manager.movement = 'test_context'
assert(not manager:update_pos(0.5, 600, 400))
assert(calls == 2)
near(manager.enemys[1].x, 120); near(manager.enemys[2].x, 220)
near(manager.enemys[1].y, 90); near(manager.enemys[2].y, 190)
ai.test_context = nil
assert(not Manager:new(1280, 720):update_pos(1, 600, 400))
print('PASS: shared AI context and two-phase movement updates')
