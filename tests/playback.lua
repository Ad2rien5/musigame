-- Run from the repository root with Lua, without an audio device.
package.path = './src/game/?.lua;' .. package.path
local position, playing, label, result, health
local source = {
    getDuration = function() return 32 end,
    tell = function() return position end,
    isPlaying = function() return playing end,
    stop = function() playing = false end,
    seek = function(_, t) position = t end,
    play = function() playing = true; return true end
}
local function noop() end
love = {
    audio = {newSource = function() return source end},
    filesystem = {read = function(path)
        local file = assert(io.open('src/game/'..path))
        local data = file:read('*a')
        file:close()
        return data
    end},
    graphics = {
        setColor=noop, circle=noop, clear=noop, rectangle=noop, push=noop, pop=noop,
        print=function(s)
            if s:match('^Movement:') then label = s end
            if s:match('^Health:') then health = s end
        end
    },
    keyboard = {isDown=function() return false end}
}
package.loaded['front.menu'] = {
    draw=function() result='menu' end,
    result=function(won) result=won and 'won' or 'lost' end
}
dofile('src/game/main.lua')
love.draw()
assert(result=='menu')
love.keypressed('return')
assert(playing and position==0)
position=8.1
love.update(0.01)
love.draw()
assert(label:find('explode'))
position=0
playing=false
love.update(0.01)
love.draw()
assert(result=='won')
love.keypressed('return')
love.update(0)
love.draw()
assert(label:find('straight') and health=='Health: 100 / 100')
local Manager = require('entities.enemy_manager').EnemyManager
Manager.update_pos=function() return true end
for i=1,5 do
    position=i*3
    love.update(3)
end
love.draw()
assert(result=='lost' and not playing and health=='Health: 0 / 100')
love.keypressed('return')
love.draw()
assert(playing and position==0 and health=='Health: 100 / 100')
love.keypressed('escape')
love.draw()
assert(result=='menu' and not playing)
print('PASS: playback clock, win, loss, retry and menu')
