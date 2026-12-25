package.path='./src/game/?.lua;'..package.path
local Arena=require("arena")
local Beat=require("audio.beat")
local Events=require("audio.events")
love={keyboard={isDown=function(k) return k=="d" end}}
local chart={list={{time=0,pattern="rain",type="straight",intensity=0.4,
    parameters={speed=150,bullet_count=4}}},beats={0,0.5,1,1.4,1.7,2}}
local reference
for _,fps in ipairs({30,60,144}) do
    local a=Arena.new(chart,"Normal",false)
    local x=a.player.x
    for i=1,fps do
        a:update(i/fps)
        if i==math.floor(fps*0.08) then assert(math.abs(a.speed-2.8)<0.001) end
        if i==math.floor(fps*0.46) then assert(math.abs(a.speed-0.25)<0.001) end
    end
    assert(math.abs(a.player.x-x-625)<0.001)
    local y=a.groups[1].manager.enemys[1].y
    assert(math.abs(y-(reference or y))<2)
    reference=y
end
local b=Beat.new(chart)
b:update(1,1/120)
assert(b.rising and b.bpm< b.upcoming)
assert(math.abs(b:offset(1.63)+0.07)<0.001)
local a=Arena.new({list={},beats={0,1,2}},"Normal",false)
assert(not a:overdrive())
a:block(0)
assert(a.charge==15)
local enemy={}
a:contact(enemy,10)
a:contact(enemy,50)
assert(a.charge==18)
a:contact({},0)
assert(a.charge==0)
a.charge=100
assert(a:overdrive() and not a:overdrive())
local score=a.score
a:update(1)
assert(math.abs(a.speed-0.65*a.beat.speed)<0.001)
a:block(1.05)
assert(a.bestStreak==1 and a.late==1 and math.abs(a.score-score-700)<0.01)
a:update(4.01)
assert(a.drive==0 and a.speed==a.beat.speed)
local file=assert(io.open("src/game/assets/king.json"))
local king=Events.new(file:read("*a"),154.091)
file:close()
king.snapBoss=true
assert(#king.beats>300 and king.beats[30]-king.beats[20]>king.beats[260]-king.beats[250])
local run=Arena.new(king,"Normal",true,true)
run.invulnerable=160
local gate=false
for frame=1,154*30 do
    run:update(frame/30)
    for _,g in ipairs(run.groups) do
        if g.pattern=="gate" then
            gate=true
            for _,e in ipairs(g.manager.enemys) do
                assert(math.abs(e.y-g.gap)>=g.half-0.001)
            end
        end
    end
end
assert(gate and run.phase=="defeated" and #run.groups==0)
print("PASS: pulses, player speed, timing, charge, Overdrive, gates and Mountain King")
