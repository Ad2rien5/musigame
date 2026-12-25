package.path="./src/game/?.lua;"..package.path
love={keyboard={isDown=function() return false end}}
local Arena=require("arena")

local Events=require("audio.events")
local function dash(t,rest)
    local a=Arena.new({list={},beats={.5,1,1.5},bpm=120,rests=rest},"Normal",false)
    a.simple=true
    a:update(t)
    a.charge=85
    a:dash(t)
    assert(a.player.dashing or a.player.dashTime>0)
    return a
end
local a=dash(.91)
assert(a.perfectPlus==1 and a.player.cooldown==.65)
a:update(.95)
assert(a.drive>0 and a.charge==0)
assert(dash(.84).verdict=="GOOD")
assert(dash(.8).player.cooldown==1.2)
assert(dash(1,{{time=.95,stop=1.1}}).charge==85)
print("PASS: legacy dash and freeze")
