local family={rain=1,wall=1,crossfire=1,burst=2,ring=2,spiral=2,seek=3,arrive=3,pursuit=3}
local Director={}
Director.__index=Director
function Director.new()
    return setmetatable({samples={},lastTime=-1,recent={},reason="Observing",speed=0},Director)
end

function Director:observe(t,p,hits,grazes,dashes,perfect,combo,blocks,cores)
    if t-self.lastTime<0.1 then return end
    local list=self.samples
    local last=list[#list] or p
    list[#list+1]={t=t,width=p.screen_x,height=p.screen_y,x=p.x,y=p.y,dx=p.x-last.x,dy=p.y-last.y,hits=hits,
        grazes=grazes,dashes=dashes,perfect=perfect,combo=combo,blocks=blocks or 0,cores=cores or 0}
    self.lastTime=t
    while list[1].t<t-15 do table.remove(list,1) end
end

local function name(e)
    return e.pattern and e.pattern~="ai" and e.pattern or e.type
end

function Director:choose(event,beat)
    local list=self.samples
    local first,last=list[1],list[#list]
    if not first or last.t-first.t<2 then return event end
    local edge,center,length,dx,dy=0,0,0,0,0
    for _,v in ipairs(list) do
        if math.min(v.x,(last.width or 1280)-v.x,v.y,(last.height or 720)-v.y)<115 then edge=edge+1 end
        if (v.x-(last.width or 1280)/2)^2+(v.y-(last.height or 720)/2)^2<170^2 then center=center+1 end
        dx,dy=dx+v.dx,dy+v.dy
        length=length+math.sqrt(v.dx^2+v.dy^2)
    end
    self.speed=length/(last.t-first.t)
    self.edge,self.center=edge/#list,center/#list
    local target,why="rain","Mixed movement"
    self.recovery=last.hits-first.hits>=2
    if self.recovery then target,why="arrive","Recovery"
    elseif last.cores-first.cores>=2 then target,why="gate","Core hunter"
    elseif last.dashes-first.dashes>=6 then target,why="wall","Frequent dash"
    elseif last.blocks-first.blocks>=5 and last.perfect-first.perfect<2 then target,why="rain","Shield practice"
    elseif self.edge>0.55 then target,why="wall","Edge camping"
    elseif self.center>0.55 then target,why="ring","Centre camping"
    elseif length>150 and math.sqrt(dx*dx+dy*dy)/length>0.72 then target,why="pursuit","Predictable path"
    elseif last.grazes-first.grazes>=4 or last.perfect-first.perfect>=2 or last.combo>=2 then
        target,why="spiral","Strong run"
    end
    if beat and not self.recovery and beat.section=="breakdown" then
        target,why="arrive","Quiet section"
    elseif beat and target=="rain" then
        if beat.dropSoon or beat.section=="drop" then target,why="crossfire","Drop"
        elseif beat.section=="intro" then target,why="rain","Intro"
        elseif beat.section=="build" then target,why="spiral","Build"
        elseif beat.upcoming>beat.bpm*1.08 and beat.bpm>0 then target,why="gate","Tempo rising"
        elseif beat.nextBass>0.6 then target,why="burst","Bass accent"
        elseif beat.nextEnergy>0.68 then target,why="spiral","High energy" end
    end
    local original=name(event)
    if original=="gate" then
        target,why="gate",self.recovery and "Wider opening" or "Beat opening"
    elseif beat and not self.recovery and self.recent[1]==target then
        target,why=original,"Chart variation"
    end
    local best,chosen=-1,original
    for _,kind in ipairs({original,target,"crossfire","rain","burst"}) do
        local fit=kind==original and 1 or 0.6
        local counter=kind==target and 1 or 0.1
        local variety=kind==self.recent[1] and 0 or kind==self.recent[2] and 0.5 or 1
        local score=0.45*fit+0.35*counter+0.20*variety
        local compatible=not beat or kind==original or (family[original] and family[original]==family[kind])
        if compatible and score>best and not (kind==self.recent[1] and kind==self.recent[2]) then
            best,chosen=score,kind
        end
    end
    self.recent={chosen,self.recent[1]}
    self.reason=string.format("%s / %s %.2f",chosen,chosen==target and why or "Music & variety",best)
    if chosen==original then return event end
    local copy={}
    for k,v in pairs(event) do copy[k]=v end
    local ai=chosen=="arrive" or chosen=="pursuit"
    copy.type=ai and chosen or "straight"
    copy.pattern=ai and "ai" or chosen
    if ai then
        copy.parameters={bullet_count=math.min(7,event.parameters.bullet_count),
            speed=math.min(chosen=="arrive" and 135 or 190,event.parameters.speed)}
    end
    return copy
end
return Director
