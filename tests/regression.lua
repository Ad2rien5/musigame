-- Run from the repository root: lua tests/regression.lua
package.path = './src/game/?.lua;' .. package.path
local keys, draws, color, savedColor, quit = {}, {}, {}, {}, nil
love = {
    keyboard = {isDown = function(key) return keys[key] or false end},
    window = {setMode = function() end, setTitle = function() end},
    event = {quit = function(reason) quit = reason or true end},
    graphics = {
        newFont = function() return {} end, clear = function() end,
        push = function() savedColor = color end,
        pop = function() color = savedColor end,
        setColor = function(...) color = {...} end,
        rectangle = function(mode, x, y, width, height)
            draws[#draws + 1] = {width = width, color = color}
        end,
        print = function(text)
            if text:match("^Health:") then draws.text = text
            elseif text:match("^Movement:") then draws.movement = text end
        end,
        printf = function() end,
        circle = function(mode, x, y, radius) draws.radius = radius end,
        getWidth = function() return 1280 end,
        getHeight = function() return 720 end,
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

local bar = require('front.health_bar')
for _, case in ipairs({{100, 1, 0.2}, {88, 0.88, 0.2}, {50, 0.5, 0.95},
                       {25, 0.25, 0.9}, {0, 0, 0.9}, {-10, 0, 0.9}, {150, 1, 0.2}}) do
    draws = {}
    bar.draw(case[1], 100)
    near(draws[2].width, 220 * case[2])
    near(draws[2].color[1], case[3])
    assert(draws.text == 'Health: ' .. case[1] .. ' / 100')
end
draws = {}; bar.draw(0, 0); near(draws[2].width, 0)
print('PASS: health bar values, thresholds and clamping')

-- Exercise the real game loop with deterministic collisions and rendering stubs.
local EnemyManager = require('entities.enemy_manager').EnemyManager
local originalUpdate = EnemyManager.update_pos
EnemyManager.update_pos = function() return true end
local GameOver = require('front.game_over')
keys = {}; dofile('src/game/main.lua'); love.load(); love.keypressed("p")
love.update(0); draws = {}; love.draw()
assert(draws.text == 'Health: 88 / 100')
love.update(2.99); draws = {}; love.draw()
assert(draws.text == 'Health: 88 / 100')
love.update(0.02); draws = {}; love.draw()
assert(draws.text == 'Health: 76 / 100')
for _ = 1, 7 do love.update(3) end
assert(GameOver.active)
draws = {}; love.draw(); assert(draws.text == 'Health: 0 / 100')
love.update(100); draws = {}; love.draw(); assert(draws.text == 'Health: 0 / 100')
love.mousepressed(710, 400, 1); assert(quit == 'restart')
love.mousepressed(570, 400, 1); assert(quit == true)
-- LÖVE restart recreates the Lua state; reload the state module and entrypoint.
package.loaded['front.game_over'] = nil
EnemyManager.update_pos = originalUpdate
dofile('src/game/main.lua'); love.load(); love.keypressed("p"); draws = {}; love.draw()
assert(draws.text == 'Health: 100 / 100')
assert(not require('front.game_over').active)
print('PASS: damage cooldown, game over freeze, restart/quit requests and fresh health')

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


-- Keyboard selection is visible, ignores unrelated keys and freezes at game over.
for key, name in ipairs({'straight', 'seek', 'flee', 'arrive'}) do
    love.keypressed(tostring(key)); draws = {}; love.draw()
    assert(draws.movement:find('Movement: ' .. name .. ' |', 1, true) == 1)
end
love.keypressed('x'); draws = {}; love.draw()
assert(draws.movement:find('Movement: arrive |', 1, true) == 1)
require('front.game_over').active = true
love.keypressed('2'); draws = {}; love.draw()
assert(draws.movement:find('Movement: arrive |', 1, true) == 1)
package.loaded['front.game_over'] = nil
dofile('src/game/main.lua'); love.load(); love.keypressed("p"); draws = {}; love.draw()
assert(draws.movement:find('Movement: straight |', 1, true) == 1)
print('PASS: movement selection, ignored keys, game over lock and restart default')
