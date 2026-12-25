package.path='./src/game/?.lua;'..package.path
local Arena=require("arena")
local Beat=require("audio.beat")
local Events=require("audio.events")
local analyze=require("audio.analyze")
love={keyboard={isDown=function() return false end}}

local function travel(chart,start,fps)
    local beat=Beat.new(chart)
    local distance=0
    for frame=0,10*fps-1 do
        beat:update(start+frame/fps,1/fps)
        assert(beat.speed>=0.1125 and beat.speed<=3)
        distance=distance+beat.speed*100/fps
    end
    return distance
end

local function chart(id,duration)
    local f=assert(io.open("src/game/assets/"..id..".json"))
    local c=Events.new(f:read("*a"),duration)
    f:close()
    return c
end

local king=chart("king",154.091)
for _,fps in ipairs({30,60,144}) do
    local prev=0
    for _,bpm in ipairs({60,90,120,150,180}) do
        local beats={}
        for i=0,32 do beats[i+1]=60*i/bpm end
        local d=travel({beats=beats,bpm=bpm},0,fps)
        assert(d>prev)
        prev=d
    end
    local slow,fast=travel(king,10,fps),travel(king,118,fps)
    assert(fast>=slow*1.5)
    print(string.format("%d FPS, Mountain King, tempo only: %.1f / %.1f px",fps,slow,fast))
end
for id,duration in pairs({can=107,turca=182,cipher=227,complex=258}) do
    local c=chart(id,duration)
    assert(#c.beats>200 and #c.sections>=5)
    local beat=Beat.new(c)
    local drop=c.sections[3]
    assert(drop.kind=="drop")
    beat:update(drop.time-0.2,0.01)
    assert(beat.dropSoon)
    beat:update(drop.time,0.01)
    assert(beat.section=="drop" and not beat.dropSoon)
end

local function dash(offset)
    local a=Arena.new({list={},beats={1}},"Normal",false)
    a.time=1+offset
    local x,y=a.player.x,a.player.y
    local shots={{x=x+90,y=y},{x=x+150,y=y},{x=x+151,y=y},{x=x,y=y,delay=2}}
    a.groups={{pattern="spiral",start=0,manager={enemys=shots}},
        {pattern="laser",start=0,manager={enemys={{x=x,y=y}}}}}
    a:dash(a.time)
    assert(#a.groups[2].manager.enemys==1 and shots[#shots].delay==2)
    return a
end
for _,sign in ipairs({1,-1}) do
    local plus=dash(sign*.06)
    assert(plus.perfectPlus==1 and plus.cleared==2 and plus.score==300)
    assert(dash(sign*.061).cleared==1)
    assert(dash(sign*.12).score==275 and dash(sign*.121).cleared==0)
end

local a=Arena.new({list={},beats={0}},"Normal",false)
for i=1,11 do
    a.player.cooldown=0
    a.charge=0
    a:dash(0)
    assert(a.charge==(i==5 and 25 or i==10 and 40 or 15))
end
assert(a.score==2750+4000 and a.bestStreak==11)
a:contact({},0)
assert(a.streak==0)

local _,_,_,_,_,tempos=analyze({
    getSampleRate=function() return 8000 end,getChannelCount=function() return 1 end,
    getSampleCount=function() return 8000*24 end,
    getSample=function(_,i)
        local period=i<96000 and 8000 or 3200
        return i%period<200 and 0.9 or 0
    end})
assert(tempos[1].bpm==60 and tempos[#tempos].bpm==150)
assert(not pcall(Events.new,{list={},events=king.list,tempos={{time=0,bpm=-1}}},155))
print("PASS: tempo changes, section warnings, shockwave boundaries and streak rewards")
