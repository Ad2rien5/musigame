package.path="./src/game/?.lua;"..package.path
love={keyboard={isDown=function() return false end}}
local Arena=require("arena")
local repertoire=require("audio.repertoire")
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
assert(not repertoire("different mix",180,{}))
for _,case in ipairs({
    {"3c5d4572bc50aa5c72b7284ab38f313418fdccb4729d69ba712108899244f20b",204.46,56.05,"ring"},
    {"7ae13d93c8721a3633faf33b6e883b6ce681a5af39cd5a6149f419ae4f62af7a",293.01,29.48,"burst"},
    {"ac655a2e52e3349c8960572eb88aa0a955a7667b9109e6d085e8cab9b0fa366c",190.04,52.48,"burst"}
}) do
    local rests={}
    local data=repertoire(case[1],case[2],rests)
    local chart=Events.new(data,case[2])
    chart.authored=true
    local run=Arena.new(chart,"Normal",false)
    local found=false
    for _,g in ipairs(run.queue) do
        if math.abs(g.start-case[3])<.001 then found=g.pattern==case[4] end
    end
    assert(found and #run.queue==#data.events and run.queue[#run.queue].event.phase)
end
print("PASS: timed dash, freeze, automatic drive and three highlight attacks")
