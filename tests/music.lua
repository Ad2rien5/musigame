package.path = './src/game/?.lua;' .. package.path
local Events = require('audio.events')
local Arena = require('arena')
love = {keyboard={isDown=function() return false end}}
local file = assert(io.open('src/game/assets/demo.json'))
local chart = file:read('*a')
file:close()
local events = Events.new(chart,32)
local fired = 0
local function fire(e)
    fired = fired+1
    assert(e.type and e.parameters.bullet_count>0)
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

-- Exercise both bundled charts through the production simulation.
for _,demo in ipairs({{"orbit",64,31},{"demo",32,16}}) do
    local f=assert(io.open("src/game/assets/"..demo[1]..".json"))
    local chart=Events.new(f:read("*a"),demo[2])
    f:close()
    assert(#chart.list==demo[3])
    local arena=Arena.new(chart,"Normal",false)
    arena.invulnerable=demo[2]+1
    for step=1,demo[2]*10 do
        arena:update(step/10)
        for _,group in ipairs(arena.groups) do
            for _,e in ipairs(group.manager.enemys) do
                assert(e.x>=-8 and e.x<=1608 and e.y>=-160 and e.y<=908)
                assert(e.vx^2+e.vy^2<=group.speed^2+0.001)
            end
        end
    end
    assert(arena.index==#chart.list+1)
end
print("PASS: both complete demo charts, arena boundaries and velocity caps")
