package.path="./src/game/?.lua;"..package.path
love={keyboard={isDown=function() return false end}}
local Arena=require("arena")
local beats={}
for i=1,24 do beats[i]=i*.5 end
local a=Arena.new({list={},beats=beats},"Normal",false)
a:update(.5)
local shots={{x=810,y=450},{x=970,y=450},{x=1000,y=450}}
a.groups={{event={},start=0,stop=4,pattern="burst",manager={enemys=shots}}}
assert(a:dash()=="dash" and #shots==3 and a.player.cooldown==1.2)
assert(a:block(.5)=="perfect" and #shots==2 and a.shieldCD==.5)
assert(not a:block(.5))
a:reflect(.3)
assert(#shots==1 and #a.returns==0)
a:reflect(1)
assert(#shots==1)
a.groups={}
a:update(1.2)
assert(a:block(1.2)=="miss" and a.verdict=="LATE")
a:update(8)
assert(a.core and a.core.expire==20)
a.player.x,a.player.y=a.core.x,a.core.y
a:update(8.01)
assert(not a.core and a.cores==1 and a.charge==30)
local catalog=require("vendor.json").decode(assert(io.open("src/game/assets/catalog.json")):read("*a"))
assert(#catalog==14)
for _,entry in ipairs(catalog) do
    local f=assert(io.open("src/game/assets/"..entry.id..".json"))
    local chart=require("audio.events").new(f:read("*a"),entry.duration)
    f:close()
    assert(#chart.list>0)
end
print("PASS: independent controls, single-target parry, core pickup, 14 charts")
