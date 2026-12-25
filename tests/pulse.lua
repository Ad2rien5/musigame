package.path="./src/game/?.lua;"..package.path
local Arena=require("arena")
local Beat=require("audio.beat")
local Events=require("audio.events")
local analyze=require("audio.analyze")
local moving=false
love={keyboard={isDown=function(k) return moving and k=="d" end}}
local function wave(t,pattern)
    return {time=t,type="straight",pattern=pattern,intensity=0.8,duration=5,
        parameters={speed=120,bullet_count=20}}
end
local beats={}
for i=0,30 do beats[i+1]=i*0.4 end
for _,bpm in ipairs({60,90,120,150,180}) do
    local period=60/bpm
    local b=Beat.new({bpm=bpm,beats={0,period,period*2}})
    b:update(period,0.01)
    local peak=b.speed
    b:update(period*1.8,0.01)
    assert(peak/b.speed>=4 and peak<=3)
end

local _,_,rests=analyze({
    getSampleRate=function() return 8000 end,getChannelCount=function() return 1 end,
    getSampleCount=function() return 24000 end,
    getSample=function(_,i)
        if i>=8000 and i<12000 then return 0 end
        if i>=12000 then return 0.002 end
        return 0.8
    end},nil,true)
assert(#rests==1 and rests[1].time==1 and rests[1].stop==1.5)
local frozen=Arena.new({list={wave(0,"rain"),wave(1.2,"burst")},beats=beats,rests=rests},"Normal",false)
frozen:update(1.01)
local shot=frozen.groups[1].manager.enemys[1]
local y,x=shot.y,frozen.player.x
moving=true
frozen:update(1.41)
moving=false
assert(#frozen.groups==1 and shot.y==y and frozen.speed==0)
assert(math.abs(frozen.player.x-x-200)<0.001)
frozen:contact({},0)
frozen:update(1.6)
frozen:contact({},0)
assert(shot.y>y and frozen.beat.thawing and frozen.player.life==100)
frozen:update(1.66)
frozen:contact({},0)
assert(frozen.player.life==80)

for _,fps in ipairs({30,60,144}) do
    local c=Events.new({sync=true,beats=beats,events={wave(0.7,"spiral"),wave(3,"tunnel")}},12)
    local a=Arena.new(c,"Normal",false)
    a.invulnerable=12
    local seen={}
    for frame=1,12*fps do
        a:update(frame/fps)
        for _,g in ipairs(a.groups) do
            if not seen[g] then
                assert(g.start==beats[g.event.beat] and a.time-g.start<=0.033001)
                seen[g]=true
                if g.pattern=="spiral" then
                    for _,e in ipairs(g.manager.enemys) do
                        local n=(g.start+e.delay)/0.4
                        assert(math.abs(n-math.floor(n+0.5))<1e-6)
                    end
                end
            end
        end
    end
    for _,g in ipairs(a.queue) do assert(seen[g]) end
end

local a=Arena.new({beats=beats,list={}},"Normal",false)
a.phase="hunt"
for n=1,5 do
    local shots={}
    for i=1,8 do shots[i]={x=680,y=360} end
    a.groups={{pattern="burst",start=0,manager={enemys=shots}}}
    a:shockwave(true)
    assert(#shots==0)
    a:reflect(1)
    assert(a.shield==math.max(0,100-25*n))
end
assert(a.score==2500 and a.reflected==32)
local e=wave(0,"rain")
e.phase="final"
a:activate({angle=0,event=e,pattern="rain",start=0,stop=4})
assert(#a.groups[#a.groups].manager.enemys==15)
print("PASS: pulses, rests, thaw grace, beat scheduling, deflection cap and shield break")
