package.path='./src/game/?.lua;'..package.path
local analyze=require("audio.analyze")
local Events=require("audio.events")
local Arena=require("arena")
local Director=require("ai.director")
local Boss=require("ai.boss")
love={keyboard={isDown=function() return false end}}
for _,tempo in ipairs({60,90,120,150,180}) do
    local events,bpm,beats=analyze({
        getSampleRate=function() return 8000 end,getChannelCount=function() return 1 end,
        getSampleCount=function() return 96000 end,
        getSample=function(_,i) return i%(480000/tempo)<200 and 0.9 or 0 end})
    assert(bpm==tempo and #beats>=tempo/5, tostring(bpm)..' vs '..tempo)
    local previous,older
    for _,e in ipairs(events) do
        local name=e.pattern=="ai" and e.type or e.pattern
        assert(not (previous==name and older==name))
        older,previous=previous,name
    end
end
for _,offset in ipairs({-0.121,-0.12,0,0.12,0.121}) do
    local a=Arena.new({list={},beats={1}},"Normal",false)
    local perfect=math.abs(offset)<=0.12
    assert(a:dash(1+offset)==(perfect and "perfect" or "dash"))
    assert(a.player.cooldown==(perfect and 0.75 or 1.5))
    assert(a.score==(perfect and 250 or 0))
    assert(a:dash(1)==nil)
end
local event={type="straight",pattern="rain",parameters={bullet_count=20,speed=200}}
for _,case in ipairs({{20,20,0,"wall"},{640,360,0,"ring"},{640,360,2,"ai"}}) do
    local d=Director.new()
    for i=0,30 do d:observe(i/10,{x=case[1],y=case[2]},i==30 and case[3] or 0,0,0,0,1) end
    assert(d:choose(event).pattern==case[4])
end
assert(event.pattern=="rain")
local f=assert(io.open("src/game/assets/nova.json"))
local chart=Events.new(f:read("*a"),90)
f:close()
for _,fps in ipairs({30,60,144}) do
    local a=Arena.new(chart,"Normal",false)
    a.invulnerable=100
    for i=1,90*fps do
        a:update(i/fps)
        assert(a.phase==Boss.phase(i/fps,90))
    end
    assert(a.phase=="defeated" and #a.groups==0)
end
print("PASS: tempo, variation, dash windows, Director and timed boss states")
