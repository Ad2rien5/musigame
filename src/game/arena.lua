local schedule=require("audio.schedule")
local Beat=require("audio.beat")
local Director=require("ai.director")
local Boss=require("ai.boss")
local Manager = require("entities.enemy_manager").EnemyManager
local Player = require("entities.player_file").Player
local Survival=require("gameplay.survival")
local Utility=require("ai.utility")
local cfg=require("config.balance")
local Arena = {}
Arena.__index = Arena
local tau = 2*math.pi
local difficulty = {Easy={0.8,0.85}, Normal={1.2,1.08}, Hard={1.45,1.2}, Expert={1.65,1.3}}

function Arena.new(chart,level,adaptive,enabled)
    local self = setmetatable({
        player=Player:new(1600,900), time=0, groups={}, warnings={}, queue={}, index=1,
        beat=Beat.new(chart), speed=1, cleared=0, perfectPlus=0, peakSpeed=0, charge=0, drive=0, streak=0, bestStreak=0,
        errorSum=0, timed=0, early=0, late=0, cues={},
        score=0, combo=1, best=1, grazes=0, hits={}, invulnerable=0,
        level=level, adaptive=adaptive, scale=1, pulse=0, sparks={}, trail={},
        mode="intro", shake=0, perfect=0, dashes=0, beats=chart.beats or {},beatIndex=1,
        director=chart.director and enabled~=false and Director.new() or nil,
        boss=chart.boss, duration=chart.duration, shield=100, returns={}, reflected=0
    },Arena)
    self.player.speed,self.player.dashSpeed=625,1250
    self.shieldCD,self.blocks,self.cores=0,0,0
    self.survival=chart.survival
    self.simple=self.survival
    self.genre=chart.genre
    self.bossName=({Rock="RIOT ENGINE",Metal="RIOT ENGINE",Rap="BASS REACTOR",Latin="HARMONIA",Classical="HARMONIA",Ragtime="HARMONIA"})[chart.genre] or "NOVA CORE"
    for i,e in ipairs(schedule(chart)) do
        local group = {event=e,id=i,pattern=e.pattern or
            ((e.type=="explode" or e.type=="bass_explosion") and "burst" or "ai"),
            angle=e.direction or i*2.4, start=e.time, stop=e.time+(e.duration or 4)}
        group.warn = math.max(0,e.time-(chart.survival and cfg.warning or e.warning or 0.6))
        self.queue[i] = group
    end
    table.sort(self.queue,function(a,b)
        return a.warn < b.warn or (a.warn==b.warn and a.id<b.id)
    end)
    return self
end

function Arena:overdrive()
    if self.charge<100 or self.drive>0 then return false end
    self.drive,self.charge=4,0
    return true
end

local rewards={[3]={500,0},[5]={1000,10},[10]={2500,25}}

function Arena:shockwave(plus)
    local radius=plus and 150 or 100
    local x,y=self.player.x,self.player.y
    self.wave={x=x,y=y,radius=radius,plus=plus}
    local cleared=0
    local parry=plus
    for _,g in ipairs(self.groups) do
        local shots=g.manager.enemys
        for i=#shots,1,-1 do
            local e=shots[i]
            if g.pattern~="laser" and self.time>=g.start+(e.delay or 0)
                and (x-e.x)^2+(y-e.y)^2<=radius^2 then
                table.remove(shots,i)
                cleared=cleared+1
                if parry then
                    self.returns[#self.returns+1]={x=e.x,y=e.y,damage=cleared<=5 and 5 or 0,boss=self.phase and self.phase~='defeated' and self.shield>0,life=1}
                    self.reflected=self.reflected+1
                    self.cues.parry=true
                end
                self.sparks[#self.sparks+1]={x=e.x,y=e.y,age=0}
            end
        end
    end
    self.cleared=self.cleared+cleared
    if cleared>0 then self.cues.clear=true end
    return cleared
end

function Arena:reflect(dt)
    for i=#self.returns,1,-1 do
        local shot=self.returns[i]
        local dx,dy=(self.bossX or 800)-shot.x,202-shot.y
        local distance=math.sqrt(dx*dx+dy*dy)
        local travel=dt*900
        if not shot.boss then
            local nearest,group,index=math.huge
            for _,g in ipairs(self.groups) do
                for j,e in ipairs(g.manager.enemys) do
                    local d=(shot.x-e.x)^2+(shot.y-e.y)^2
                    if d<nearest and self.time>=g.start+(e.delay or 0) then nearest,group,index=d,g,j end
                end
            end
            shot.life=shot.life-dt
            if not group or shot.life<=0 then table.remove(self.returns,i)
            else
                local e=group.manager.enemys[index]
                if nearest<=(travel+10)^2 then
                    table.remove(group.manager.enemys,index)
                    table.remove(self.returns,i)
                    self.cleared=self.cleared+1
                    self.sparks[#self.sparks+1]={x=e.x,y=e.y,age=0}
                else
                    local step=travel/math.sqrt(nearest)
                    shot.x,shot.y=shot.x+(e.x-shot.x)*step,shot.y+(e.y-shot.y)*step
                end
            end
        elseif not self.phase or self.phase=="defeated" then
            table.remove(self.returns,i)
        elseif distance<=travel+18 then
            table.remove(self.returns,i)
            if self.shield>0 then
                self.shield=math.max(0,self.shield-shot.damage)
                if self.shield==0 then
                    self.score=self.score+2500
                    self.broken=self.time
                    self.cues.shield=true
                end
            end
        else
            shot.x,shot.y=shot.x+dx/distance*travel,shot.y+dy/distance*travel
        end
    end
end

function Arena:dash(time)
    if self.player.cooldown>0 then return end
    self.player:dash()
    self.dashes=self.dashes+1
    if self.survival then return Survival.dash(self,time) end
    if self.simple then
        if self:block(time)=="perfect" then
            self.player.cooldown=.65
            return "perfect"
        end
        self.verdict="DASH"
    end
    return "dash"
end

function Arena:windows()
    if not self.simple then return .13,.06 end
    local period=60/math.max(1,self.beat.bpm)
    return math.min(self.survival and cfg.good or .18,period*.45),math.min(self.survival and cfg.perfect or .1,period*.25)
end

function Arena:block(time)
    if self.shieldCD>0 then return end
    self.blocks=self.blocks+1
    self.feedback=self.time
    local offset=not self.beat.frozen and self.beat:offset(time)
    if offset then
        self.errorSum=self.errorSum+math.abs(offset)
        self.timed=self.timed+1
        if offset<0 then self.early=self.early+1 elseif offset>0 then self.late=self.late+1 end
    end
    local good,perfect=self:windows()
    if offset and math.abs(offset)<=good+.000001 then
        self.charge=math.min(100,self.charge+15)
        self.streak=self.streak+1
        self.bestStreak=math.max(self.streak,self.bestStreak)
        self.shieldCD=0.5
        self.combo=math.min(5,self.combo+0.2)
        self.best=math.max(self.best,self.combo)
        self.perfect=self.perfect+1
        local plus=math.abs(offset)<=perfect+.000001
        if plus then self.perfectPlus=self.perfectPlus+1 end
        self.verdict=plus and 'PERFECT' or 'GOOD'
        local cleared=self:shockwave(plus)
        local reward=rewards[self.streak]
        if reward then
            self.charge=math.min(100,self.charge+reward[2])
            self.cues.streak=true
        end
        self.flashBonus=(250+cleared*25+(reward and reward[1] or 0))*(self.drive>0 and 2 or 1)
        self.score=self.score+self.flashBonus
        self.flash=self.time
        return "perfect"
    end
    self.streak,self.shieldCD=0,1
    self.verdict=offset and (offset<0 and "EARLY" or "LATE") or "NO BEAT"
    return "miss"
end

local function prepare(g,p)
    g.x,g.y = 800,450
    if (p.x-800)^2+(p.y-450)^2 < 210^2 then g.x = 320 end
    if g.event.phase then g.x,g.y=800,202 end
    g.gap = 220+(g.id*157)%460
    g.vertical = g.id%2==0
    g.line = g.vertical and p.x or p.y
end

local function place(g,e,i,n)
    local t = (i-0.5)/n
    local a = g.angle+0.38+t*(tau-0.76)
    local kind = g.pattern
    if kind=="rain" then
        e.x,e.y = 1600*t,-(i%4)*42
        e.vx,e.vy = 0,g.speed
    elseif kind=="wall" or kind=="crossfire" or kind=="gate" or kind=="tunnel" then
        local left = kind=="crossfire" and i%2==0 or kind~="crossfire" and g.vertical
        e.x,e.y = left and 0 or 1600, t*(900-2*g.half)
        e.side=e.y>=g.gap-g.half and 1 or -1
        if e.side==1 then e.y=e.y+2*g.half end
        e.baseY=e.y
        e.vx,e.vy = left and g.speed or -g.speed,0
    elseif kind=="burst" or kind=="spiral" or kind=="ring" then
        e.angle=a
        if g.barrage and i%2==0 and g.event.beat and g.beats[g.event.beat+1] then
            e.delay=g.beats[g.event.beat+1]-g.start
        end
        if kind=="spiral" then e.angle = g.angle+(i%3)*tau/3+math.floor(i/3)*0.32 end
        if kind=="spiral" then
            local arm=math.floor((i-1)/3)
            local beat=g.event.beat
            if beat then
                -- Release each three-pronged arm on a beat, cycling through four beats.
                local at=g.beats[beat+arm%4]
                e.delay=at and at-g.start or 0
                e.angle=e.angle+arm*0.18
            else e.delay=arm*0.085 end
        end
        e.x,e.y = g.x+26*math.cos(e.angle),g.y+26*math.sin(e.angle)
        e.vx,e.vy = g.speed*math.cos(e.angle),g.speed*math.sin(e.angle)
    else
        local side = (i+g.id)%4
        e.x = side==0 and 1 or side==1 and 1599 or 1600*t
        e.y = side==2 and 1 or side==3 and 899 or 900*t
        e.vx,e.vy = (800-e.x)*0.22,(450-e.y)*0.22
        e.phase = i*2.4+g.id
        e.burst_angle = a
    end
end

function Arena:activate(g)
    local e,p = g.event,self.player
    local factors = difficulty[self.level]
    local count = math.min(80,math.max(1,math.floor(e.parameters.bullet_count*factors[1]*self.scale+0.5)))
    if self.director and self.beat.base>1.2 then
        count=math.max(1,math.floor(count*math.max(0.68,1.6-self.beat.base/2)))
    end
    if e.phase and self.shield==0 then count=math.max(1,math.floor(count*0.75+0.5)) end
    g.beats=self.beats
    g.speed = e.parameters.speed*factors[2]
    self.mode,self.pulse = g.pattern=="ai" and e.type or g.pattern,e.intensity
    if e.intensity>=0.78 and g.pattern~="laser" then self.cues.impact=true end
    local m = Manager:new(1600,900)
    g.manager = m
    m.player_size,m.movement = p.hitbox,e.type=="bass_explosion" and "explode" or e.type
    m:update_status(g.speed,7)
    if g.shots then
        m.enemys=g.shots
        for i=#g.shots,1,-1 do
            local shot=g.shots[i]
            if (shot.x-p.x)^2+(shot.y-p.y)^2<90^2 then table.remove(g.shots,i) end
        end
    elseif g.pattern=="laser" then
        if g.start==g.warn then g.line=g.line+((g.line>320) and -150 or 150) end
        g.stop=math.min(g.stop,g.start+0.4)
    else
        for i=1,count do
            local enemy = m:add()
            enemy.noWrap=true
            place(g,enemy,i,count)
            if (enemy.x-p.x)^2+(enemy.y-p.y)^2 < 90^2 then table.remove(m.enemys) end
        end
    end
    self.groups[#self.groups+1]=g
end

local staticBeat={bands={0,0,0},pulse=0,energy=0}
local function advanceGroup(g,dt,p,time,speed,b)
    local m = g.manager
    local motion=math.max(0,math.min(dt,time-g.start))*speed
    if g.shots then Utility.advance(g,motion,p);return end
    g.motion=(g.motion or 0)+motion
    if g.pattern=="ring" then
        g.radius=(g.radius or 0)+motion*g.speed*(1+0.45*b.bands[1])
    end
    if g.pattern=="tunnel" then
        g.offset=(35+65*(g.guitar and b.bands[2] or b.energy))*math.sin(g.motion*2.2)
    end
    if g.pattern=="ai" then m:update_pos(dt,p.x,p.y,dt*speed) end
    for i=#m.enemys,1,-1 do
        local e=m.enemys[i]
        if g.pattern~="ai" then
            local age=time-g.start-(e.delay or 0)
            -- A delayed spiral shot may have become unsafe since its warning.
            if e.delay and e.delay>0 and age>=0 and not e.launched then
                e.launched=true
                if (e.x-p.x)^2+(e.y-p.y)^2 < 75^2 then e.cancelled=true end
            end
            if g.pattern=="ring" then
                local r=26+260*(1-math.cos(g.radius/130))/2
                local a=e.angle+g.motion*0.42
                e.x,e.y=g.x+r*math.cos(a),g.y+r*math.sin(a)
            elseif age>0 then
                local step=math.min(age,dt)*speed
                if g.pattern=="gate" or g.pattern=="tunnel" then
                    -- Compress each bank towards the edge without losing shots offscreen.
                    local span=e.side==1 and 900-g.gap-g.half or g.gap-g.half
                    local edge=e.side==1 and 900-e.baseY or e.baseY
                    e.y=e.baseY+((g.offset or 0)+e.side*(g.bass and 65*b.bands[1] or 42*b.pulse))*edge/span
                end
                e.x,e.y=e.x+e.vx*step,e.y+e.vy*step
            end
        end
        if e.cancelled or e.x < -8 or e.x > 1608 or e.y > 908 or
            (e.y < -8 and g.pattern~="rain") then table.remove(m.enemys,i) end
    end
end

function Arena:contact(e,distance)
    local p=self.player
    if self.training or self.beat.frozen or self.beat.thawing or p.dashing or self.invulnerable>0 then e.near=false; return end
    if distance < p.hitbox then
        self.streak=0
        self.charge=math.max(0,self.charge-20)
        p:hit(20)
        self.hits[#self.hits+1]=self.time
        self.invulnerable,self.combo,self.shake=1.5,1,0.18
        self.sparks[#self.sparks+1]={x=p.x,y=p.y,age=0,hit=true}
        e.grazed=true
    elseif distance < p.hitbox+(self.survival and cfg.near or 17) and not e.grazed then
        e.near=true
        self.nearUntil=self.time+0.07
    elseif e.near and not e.grazed then
        e.grazed=true
        self.lastRisk=self.time
        self.grazes=self.grazes+1
        if not self.survival then self.charge=math.min(100,self.charge+3) end
        self.combo=math.min(5,self.combo+0.2)
        self.best=math.max(self.combo,self.best)
        local bonus=math.floor(50*self.combo+0.5)*(self.drive>0 and 2 or 1)
        self.score=self.score+bonus
        self.sparks[#self.sparks+1]={x=e.x or p.x,y=e.y or p.y,age=0,bonus=bonus}
    end
end

function Arena:step(dt)
    local p=self.player
    self.time=self.time+dt
    local t=self.time
    self.shieldCD=math.max(0,self.shieldCD-dt)
    self.invulnerable=math.max(0,self.invulnerable-dt)
    self.shake=math.max(0,self.shake-dt)
    self.pulse=math.max(0,self.pulse-1.6*dt)
    local b=self.beat
    local previous,dropSoon,section=b.index,b.dropSoon,b.section
    local wasFrozen=b.frozen
    b:update(t,dt)
    if b.frozen and not wasFrozen then self.cues.freeze=true end
    if wasFrozen and not b.frozen then
        self.cues.resume=true
        self.resumed=t
    end
    self.beatIndex=math.max(1,b.index)
    if previous~=b.index and b.strong then self.cues.pulse=true end
    if b.dropSoon and not dropSoon then self.cues.rise=true end
    if self.lastBase and b.base<self.lastBase-0.24 and t>(self.nextFall or 0) then
        self.cues.fall,self.nextFall=true,t+3
    end
    if t>=(self.sampleAt or 0) then self.lastBase,self.sampleAt=b.base,t+1 end
    if section~=b.section then
        if b.section=="drop" then self.cues.impact=true end
        if b.section=="breakdown" then self.cues.fall,self.nextFall=true,t+3 end
    end
    if b.rising and not b.dropSoon and t>(self.nextRise or 0) then
        self.cues.rise,self.nextRise=true,t+4
    end
    self.score=self.score+(self.survival and 8 or 100)*(dt+math.min(dt,self.drive))
    self.speed=(self.static and 1 or b.speed)*(self.drive>0 and 0.65 or 1)
    self.peakSpeed=math.max(self.peakSpeed,self.speed)
    self.drive=math.max(0,self.drive-dt)
    if self.drive<1e-8 then self.drive=0 end
    for _,list in ipairs({self.sparks,self.trail}) do
        for i=#list,1,-1 do
            local s=list[i]
            s.age=s.age+dt
            if s.age>(s.life or 0.42) then table.remove(list,i) end
        end
    end
    p:update(dt)
    if self.core and b.index>=self.core.expire then self.core=nil end
    if self.survival then Survival.update(self,dt) end
    if self.simple and not self.survival and not b.frozen and self:overdrive() then self.cues.drive=true end
    if not self.simple and not self.training and not b.frozen and previous~=b.index and b.index%16==0 then
        for j=1,16 do
            local x,y=140+(j*373+b.index*47)%1320,160+(j*233+b.index*53)%580
            local safe=(x-p.x)^2+(y-p.y)^2>120^2
            for _,group in ipairs(self.groups) do
                if group.pattern=="laser" and math.abs((group.vertical and x or y)-group.line)<100 then safe=false end
                for _,e in ipairs(group.manager.enemys) do
                    if (e.x-x)^2+(e.y-y)^2<100^2 then safe=false end
                end
            end
            if safe then self.core={x=x,y=y,expire=b.index+4}; break end
        end
    end
    if self.core and (p.x-self.core.x)^2+(p.y-self.core.y)^2<=32^2 then
        self.core=nil
        self.charge=math.min(100,self.charge+15)
        self.score,self.cores=self.score+150,self.cores+1
        self.combo=math.min(5,self.combo+0.3)
        self.best=math.max(self.best,self.combo)
        self.cues.combo=true
    end
    if self.boss then
        local prev=self.phase
        self.phase,self.remaining=Boss.phase(t,self.beat.chart.bossEnd or self.duration)
        if self.survival and self.phase and self.shield<=0 then self.phase="defeated" end
        if self.phase=="intro" and not prev then self.cues.arrival=true end
    end
    if not b.frozen then self:reflect(dt) end
    if self.director and not self.survival then self.director:observe(t,p,#self.hits,self.grazes,self.dashes,self.perfect,self.combo,self.blocks,self.cores) end
    if not self.lastTrail or t-self.lastTrail>0.016 then
        self.trail[#self.trail+1]={x=p.x,y=p.y,age=0,life=p.dashing and 0.25 or 0.11}
        self.lastTrail=t
    end
    if self.adaptive and t>=15 then
        local recent=0
        for _,hit in ipairs(self.hits) do if hit>t-15 then recent=recent+1 end end
        local target=recent>=2 and 0.8 or recent==0 and 1.2 or 1
        self.scale=self.scale+math.max(-dt*0.04,math.min(dt*0.04,target-self.scale))
    end
    while self.queue[self.index] and self.queue[self.index].warn<=t do
        local g=self.queue[self.index]
        if self.director and not self.survival and not g.event.phase and g.pattern~="tunnel" then
            local selected=self.director:choose(g.event,b)
            if selected~=g.event then g.event,g.pattern=selected,selected.pattern end
        end
        if not self.survival and g.event.phase and g.pattern~="laser" then
            local styles={["RIOT ENGINE"]={"crossfire","burst"},["BASS REACTOR"]={"ring","wall"},HARMONIA={"spiral","ring"}}
            local style=styles[self.bossName]
            if style then g.pattern=style[1+g.id%2] end
        end
        if self.genre=="Rock" or self.genre=="Metal" then
            if g.pattern=="gate" then g.pattern="tunnel" end
            g.guitar=g.pattern=="tunnel"
        end
        if self.genre=="Rap" and g.pattern=="gate" then g.bass=true end
        if g.pattern=="burst" and b.nextBass>0.6 then g.barrage=true end
        g.half=self.director and (self.director.recovery or b.base>1.25) and 105 or 70
        if g.pattern=="laser" then self.cues.laser=true end
        prepare(g,p)
        local accepted=true
        if self.survival and not self.custom and self.director then
            local f=difficulty[self.level]
            local params=g.event.parameters
            accepted=not b.frozen and g.start-t>=.599 and Utility.choose(self,g,
                params.bullet_count*f[1]*self.scale,math.max(190,params.speed)*f[2]*1.3)
        end
        if accepted and not (self.survival and g.event.phase and self.shield<=0) then self.warnings[#self.warnings+1]=g end
        self.index=self.index+1
    end
    for i=#self.warnings,1,-1 do
        local g=self.warnings[i]
        if g.start<=t+1e-8 then
            if g.stop>t and not b.frozen then self:activate(g) end
            table.remove(self.warnings,i)
        end
    end
    for i=#self.groups,1,-1 do
        local g=self.groups[i]
        if b.frozen then
            g.stop=g.stop+dt
            for _,e in ipairs(g.manager.enemys) do
                e.near=false
                if e.delay and e.delay>0 and not e.launched and g.start+e.delay<=t then e.cancelled=true end
            end
        elseif t>=g.stop or (g.event.phase and self.phase=="defeated") then table.remove(self.groups,i)
        else
            advanceGroup(g,dt,p,t,self.speed,self.static and staticBeat or b)
            if g.pattern=="laser" then
                self:contact(g,math.abs((g.vertical and p.x or p.y)-g.line)-7)
            end
            for _,e in ipairs(g.manager.enemys) do
                if t>=g.start+(e.delay or 0) then
                    self:contact(e,math.sqrt((e.x-p.x)^2+(e.y-p.y)^2)-e.size)
                end
            end
        end
    end
end

function Arena:update(seconds)
    -- Substep against the audio clock to avoid tunnelling at low frame rates.
    repeat
        self:step(math.min(1/240,math.max(0,seconds-self.time)))
    until self.time>=seconds or self.player.life==0
end

function Arena:finish(won,duration)
    self.score=math.floor(self.score+(won and self.player.life*10 or 0)+0.5)
    local ratio=self.time/duration
    self.rank=won and (#self.hits==0 and "S" or #self.hits<=2 and "A" or "B")
        or (ratio>=0.5 and "C" or "D")
end

return Arena
