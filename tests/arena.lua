package.path='./src/game/?.lua;'..package.path
local Arena=require("arena")
local Events=require("audio.events")
local down={}
love={keyboard={isDown=function(k) return down[k] end}}
local function new()
    return Arena.new({list={}},"Normal",true)
end
for _,fps in ipairs({30,60,144}) do
    local a=new()
    down={w=true,d=true}
    a.player:dash()
    down={}
    for i=1,fps do a:update(i/fps) end
    assert(math.abs(a.player.x-800-187.5/math.sqrt(2))<0.001)
    a.player:dash()
    assert(a.player.dashTime==0)
    a:update(1.51)
    down={a=true,lshift=true}
    local x=a.player.x
    a:update(2.51)
    assert(math.abs(x-a.player.x-281.25)<0.001)
end
down={}
local a=new()
local e={}
a.player:dash()
a:update(0.1)
a:contact(e,0)
a:contact(e,10)
assert(a.player.life==100 and a.grazes==0)
a:update(0.2)
a:contact(e,10)
a:contact(e,10)
assert(a.grazes==0)
a:contact(e,26)
assert(a.grazes==1 and a.combo>1)
e={}
a:contact(e,10)
a:contact(e,0)
a:contact(e,0)
a:contact(e,40)
assert(a.player.life==80 and a.combo==1 and a.grazes==1)
a:update(2)
a:contact(e,0)
assert(a.player.life==60)
local function event(t,name)
    return {time=t,type="straight",pattern=name,duration=3,intensity=1,
        parameters={bullet_count=10,speed=200}}
end
local chart=Events.new({event(1,"wall"),event(2,"rain")},10)
a=Arena.new(chart,"Normal",false)
a:update(0.5)
assert(#a.warnings==1 and #a.groups==0)
a:update(2.1)
assert(#a.groups==2)
a:update(4.1)
assert(#a.groups==1)
a:update(5.1)
assert(#a.groups==0)
a=new()
a:update(22)
assert(a.scale==1.2)
a:contact({},0)
a:update(24)
a:contact({},0)
a:update(35)
assert(a.scale==0.8)
print("PASS: dash, precision, graze, overlap, invulnerability, adaptive limits")
