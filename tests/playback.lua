package.path='./src/game/?.lua;'..package.path
local time,playing,screen,saved
local function noop() end
local source={
    play=function() playing=true;return true end,
    stop=function() playing=false end,
    pause=function() playing=false end,
    isPlaying=function() return playing end,
    tell=function() return time end,
    seek=function(_,t) time=t end,
    setVolume=noop
}
local track={source=source,name="Test",events={list={}},duration=10}
package.loaded["audio.tracks"]={demo=function() return track end}
local function show(s) screen=s end
package.loaded["front.menu"]={load=noop,draw=show,overlay=show}
package.loaded["front.arena_view"]={draw=show}
love={window={setMode=noop,setTitle=noop},keyboard={isDown=function() return false end},
    filesystem={setIdentity=noop,read=function() return saved end,
        write=function(_,bytes) saved=bytes; return true end}}
dofile("src/game/main.lua")
love.load()
love.draw()
assert(screen.state=="menu")
love.keypressed("return")
assert(playing and time==0)
time=2
love.update(2)
love.keypressed("space")
love.keypressed("escape")
love.update(5)
assert(screen.state=="paused" and not playing and screen.arena.time==2)
assert(screen.arena.player.dashTime==0.15)
love.keypressed("escape")
assert(playing and time==2)
time=3
love.update(1)
love.focus(false)
assert(screen.state=="paused")
love.keypressed("r")
assert(time==0 and screen.arena.score==0)
playing=false
love.update(0)
assert(screen.state=="won" and screen.record==2000 and saved)
love.keypressed("return")
local a=screen.arena
assert(a.player.life==100 and a.grazes==0)
for i=1,5 do
    time=i*1.7
    love.update(1.7)
    a:contact({},0)
end
love.update(0.01)
assert(screen.state=="lost" and not playing and screen.record==2000)
love.keypressed("escape")
love.keypressed("l")
assert(screen.record==0)
dofile("src/game/main.lua")
love.load()
love.draw()
assert(screen.record==2000)
print("PASS: playback, pause, focus, retry, win, loss and saved difficulty records")
