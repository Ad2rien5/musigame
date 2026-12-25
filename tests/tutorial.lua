package.path="./src/game/?.lua;"..package.path
local now
local audio={stop=function() end,play=function() return true end,isPlaying=function() return true end,
    seek=function(_,t) now=t end,tell=function() return now end,setVolume=function() end}
love={keyboard={isDown=function(k) return k=="lshift" end}}
package.loaded["audio.tracks"]={demo=function(id)
    local f=assert(io.open("src/game/assets/"..id..".json"))
    local events=require("audio.events").new(f:read("*a"),230)
    f:close()
    return {source=audio,events=events,id=id}
end}
local lesson=require("tutorial")
local original={source=audio}
local s={track=original,volume=60}
lesson.open(s,false)
local function advance(dt)
    now=now+dt
    return lesson.update(s)
end
s.arena.player.x=860
advance(.1)
advance(1)
assert(s.lesson.index==2)
advance(8.1)
advance(1)
assert(s.lesson.index==3)
advance(6.1)
assert(s.lesson.fast)
advance(5.1)
advance(1)
for i=4,6 do
    assert(s.lesson.index==i)
    advance(.01)
    advance(s.arena.beat.eta)
    assert(s.arena:dash(now)=="perfect")
    if i==5 then assert(s.arena:overdrive()) end
    advance(.5)
    assert(s.lesson.success)
    assert((advance(3.1)==true)==(i==6))
end
lesson.close(s)
assert(s.track==original and not s.arena)
print("PASS: all six interactive lessons and original track restoration")
