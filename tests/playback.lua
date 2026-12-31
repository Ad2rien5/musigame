package.path='./src/game/?.lua;'..package.path
local time,playing,screen
local saved={}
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
local track={source=source,name="Test",audioId="A",chartId="B",events={list={},beats={}},duration=10}
package.loaded["audio.tracks"]={demo=function() return track end}
local function show(s) screen=s end
package.loaded["audio.fx"]={load=noop,play=noop,motor=noop}
package.loaded["front.screen"]={draw=function(render) render() end}
package.loaded["front.menu"]={load=noop,draw=show,overlay=show}
package.loaded["front.arena_view"]={draw=show}
package.loaded["front.home"]={draw=show,key=function(_,key) return ({["return"]="run",escape="back"})[key] end}
local ctrl=false
love={system={getOS=function() return "Linux" end},window={setFullscreen=function() return true end,setMode=noop,setTitle=noop},keyboard={isDown=function(key) return ctrl and key=="lctrl" end},
    filesystem={setIdentity=noop,read=function(path) return saved[path] end,
        write=function(path,bytes) saved[path]=bytes; return true end}}
dofile("src/game/main.lua")
love.load({"--legacy"})
love.draw()
assert(screen.state=="menu")
love.keypressed("return")
assert(screen.state=="run")
ctrl=true
love.keypressed("return")
assert(screen.fullscreen and screen.state=="run")
love.keypressed("return")
ctrl=false
assert(not screen.fullscreen)
for i=1,3 do
    love.keypressed(tostring(i))
    assert(screen.run["f"..i])
    love.keypressed("f"..i)
    assert(not screen.run["f"..i])
end
love.keypressed("escape")
love.keypressed("v")
assert(screen.state=="tutorial")
love.keypressed("return")
assert(screen.lesson.index==2)
love.keypressed("escape")
assert(screen.tutorialVersion==9)
assert(screen.state=="countdown" and not playing)
love.update(3)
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
love.update(3)
playing=false
love.update(0.1)
assert(screen.state=="menu" and screen.record==0)
love.keypressed("v")
love.update(3)
time=9.95
love.update(0.01)
playing=false
love.update(0.05)
assert(screen.state=="won" and screen.record==1080 and saved)
love.keypressed("return")
love.update(3)
local a=screen.arena
assert(a.player.life==100 and a.grazes==0)
for i=1,5 do
    time=i*1.7
    love.update(1.7)
    a:contact({},0)
end
love.update(0.01)
love.update(0.5)
assert(screen.state=="lost" and not playing and screen.record==1080)
love.keypressed("escape")
love.keypressed("l")
assert(screen.record==0)
dofile("src/game/main.lua")
love.load({"--legacy"})
love.draw()
assert(screen.record==0 and screen.level=="Hard" and screen.taught)
love.keypressed("l")
love.keypressed("l")
love.keypressed("l")
assert(screen.record==1080 and screen.badges.clean)
track.chartId="C"
require("profile").refresh(screen)
assert(screen.record==0)
print("PASS: playback, pause, focus, retry, win, loss and saved difficulty records")
