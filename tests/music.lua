package.path = './src/game/?.lua;' .. package.path
local Events = require('audio.events')
local Manager = require('entities.enemy_manager').EnemyManager
local file = assert(io.open('src/game/assets/demo.json'))
local chart = file:read('*a')
file:close()
local events = Events.new(chart,32)
local m = Manager:new(1280,720)
local player = {x=640,y=360}
local fired = 0
local function fire(e)
    fired = fired+1
    Events.wave(m,e,player)
    assert(#m.enemys == e.parameters.bullet_count)
    for i=1,60 do m:update_pos(1/60,640+i,360) end
    for _,enemy in ipairs(m.enemys) do
        assert(enemy.x >= 0 and enemy.x < 1280 and enemy.y >= 0 and enemy.y < 720)
        assert(enemy.vx^2+enemy.vy^2 <= m.speed^2+0.001)
    end
end
events:advance(0,fire)
events:advance(0,fire)
assert(fired==1)
events:advance(6.7,fire)
assert(fired==4)
events:advance(32,fire)
assert(fired==16)
assert(not pcall(Events.new,chart,10))
assert(not pcall(Events.new,'[]',32))
assert(not pcall(Events.new,chart:gsub('wander','bad'),32))
local analyze = require('audio.analyze')
local sound = {
    getSampleRate=function() return 8000 end,
    getChannelCount=function() return 1 end,
    getSampleCount=function() return 80000 end,
    getSample=function(_,i) return i%16000 < 800 and math.sin(i*0.1) or 0 end
}
local generated = Events.new(analyze(sound),10)
assert(#generated.list==5)
for i,e in ipairs(generated.list) do assert(e.time==(i-1)*2) end
sound.getSample=function() return 0 end
assert(not pcall(analyze,sound))
print('PASS: demo waves, skipped frames, chart validation, onsets and silence')
