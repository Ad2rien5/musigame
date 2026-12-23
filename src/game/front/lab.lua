local Manager=require("entities.enemy_manager").EnemyManager
local Player=require("entities.player_file").Player
local label=require("front.menu").label
local View=require("front.arena_view")
local Director=require("ai.director")
local Boss=require("ai.boss")
local Lab={}
Lab.__index=Lab
local modes={
    {"straight","Constant diagonal velocity."},
    {"seek","Steer toward the player at full speed."},
    {"flee","Move away from the player."},
    {"arrive","Slow down within 160 pixels of the target.",160},
    {"wander","Follow a gradually changing heading."},
    {"pursuit","Intercept the predicted player position."},
    {"evade","Avoid a nearby enemy's predicted path.",150},
    {"obstacle_avoidance","Steer around the marked circles toward the player."},
    {"separation","Keep neighbours at a distance.",100},
    {"alignment","Match the heading of nearby enemies.",250},
    {"cohesion","Approach the local group centre.",250},
    {"explode","Move radially away from a shared origin."}
}

function Lab.new(track,volume)
    local self=setmetatable({track=track,volume=volume,manager=Manager:new(1280,720),player=Player:new(1280,720),
        director=Director.new(),clock=0,index=1,vx=0,vy=0,count=14,vectors=true,ranges=false,slow=false,frozen=false},Lab)
    self:populate()
    return self
end

function Lab:populate()
    local m=self.manager
    m.enemys={}
    m.movement=modes[self.index][1]
    m.last_x=nil
    for i=1,self.count do
        local e=m:add()
        local a=i*math.pi*2/self.count
        local r=m.movement=="explode" and 30 or 200
        e.x,e.y=640+r*math.cos(a),380+r*math.sin(a)
        e.burst_angle=a
    end
end

function Lab:key(k)
    local m=self.manager
    if k=="m" and self.track then
        local source=self.track.source
        source:stop()
        if self.beat then self.beat=nil
        else
            self.beat=require("audio.beat").new(self.track.events)
            source:setVolume(self.volume/100)
            if not self.frozen then source:play() end
        end
    elseif k=="i" then self.inspect=not self.inspect
    elseif k=="v" then self.vectors=not self.vectors
    elseif k=="b" then self.ranges=not self.ranges
    elseif k=="t" then self.slow=not self.slow
    elseif k=="p" then
        self.frozen=not self.frozen
        if self.beat then
            if self.frozen then self.track.source:pause() else self.track.source:play() end
        end
    elseif k=="-" or k=="=" then m:update_status(math.max(25,math.min(600,m.speed+(k=="-" and -25 or 25))))
    elseif k=="[" or k=="]" then
        self.count=math.min(150,math.max(1,self.count+(k=="[" and -1 or 1)))
        self:populate()
    elseif k=="tab" or k=="q" or k=="e" then
        self.index=(self.index-1+(k=="q" and -1 or 1))%#modes+1
        self:populate()
    elseif tonumber(k) and tonumber(k)>0 then
        self.index=tonumber(k)
        self:populate()
    elseif k=="r" then self:populate()
    elseif k=="space" and not self.frozen then self.player:dash() end
end

function Lab:update(dt)
    if self.frozen then return end
    if self.beat then
        local source=self.track.source
        if not source:isPlaying() then source:play() end
        self.beat:update(source:tell("seconds"),dt)
    end
    dt=dt*(self.slow and 0.25 or 1)
    local p=self.player
    local x,y=p.x,p.y
    p:update(dt)
    self.vx,self.vy=0,0
    if dt>0 then self.vx,self.vy=(p.x-x)/dt,(p.y-y)/dt end
    self.manager:update_pos(dt,p.x,p.y,self.beat and self.beat.speed*dt)
    self.clock=self.clock+dt
    self.director:observe(self.clock,p,0,0,0,0,1)
    if self.clock>=(self.nextDecision or 2) then
        self.nextDecision=self.clock+2
        self.director:choose({type="straight",pattern="rain",parameters={bullet_count=14,speed=200}},self.beat)
    end
end

function Lab:draw()
    local g,m=love.graphics,self.manager
    local mode=modes[self.index]
    g.setColor(0.043,0.043,0.102);g.rectangle("fill",0,0,1280,720)
    local mint={0.33,0.96,0.85}
    g.setColor(0.69,0.54,1,0.6)
    if m.movement=="obstacle_avoidance" then
        for _,o in ipairs(m.obstacles) do g.circle("line",o.x,o.y,o.radius) end
    end
    if self.ranges and mode[3] and self.index==4 then g.circle("line",self.player.x,self.player.y,160) end
    for _,e in ipairs(m.enemys) do
        if self.ranges and mode[3] and self.index~=4 then
            g.setColor(0.69,0.54,1,0.22)
            g.circle("line",e.x,e.y,mode[3])
        end
        if self.vectors then
            g.setColor(1,0.72,0.3)
            local x,y=e.x+e.vx*0.19,e.y+e.vy*0.19
            g.line(e.x,e.y,x,y)
            g.circle("fill",x,y,3)
            if m.movement=="pursuit" then
                local dx,dy=self.player.x-e.x,self.player.y-e.y
                local lead=math.min(0.45,math.sqrt(dx*dx+dy*dy)/m.speed)
                g.setColor(mint)
                g.circle("line",self.player.x+self.vx*lead,self.player.y+self.vy*lead,5)
            end
        end
        g.setColor(1,0.29,0.49)
        g.circle("fill",e.x,e.y,7)
    end
    View.player(self.player,0)
    label(24,"AI Lab    /    "..m.movement,32,20,mint)
    label(16,mode[2],32,59)
    label(16,string.format("%d agents    /    %d px/s    /    %s",self.count,m.speed,self.frozen and "Paused" or self.slow and "0.25x" or "1x"),750,26,nil,500,"right")
    label(14,"M   Music Lab      /      I   Director + boss timeline",750,59,mint,500,"right")
    if self.beat then
        local b=self.beat
        g.setColor(0.06,0.06,0.14,0.96)
        g.rectangle("fill",240,492,800,144,14)
        label(19,string.format("MUSIC LAB      %.0f BPM      /      %.2fx speed      /      %s",b.bpm,b.speed,b.rising and "RISING" or "LIVE"),0,506,mint,1280)
        for i,name in ipairs({"Energy","Bass","Mid","High"}) do
            local x=286+180*(i-1)
            label(14,name,x,544)
            g.setColor(mint)
            g.rectangle("fill",x,568,150*(i==1 and b.energy or b.bands[i-1]),6)
        end
        label(16,"Director    /    "..self.director.reason,0,594,mint,1280)
    elseif self.inspect then
        g.setColor(0.06,0.06,0.14,0.95)
        g.rectangle("fill",240,492,800,144,14)
        label(16,"Director    /    "..self.director.reason,0,510,mint,1280)
        label(14,"Move to change the decision. Boss preview loops every 35 seconds.",0,543,nil,1280)
        local phase=Boss.phase(55+self.clock%35,90)
        for i,k in ipairs({"intro","spiral","hunt","final","defeated"}) do
            label(19,k,265+150*(i-1),584,k==phase and mint or {0.52,0.51,0.7},150)
        end
    end
    label(16,"Q / E   Behaviour      [ / ]   Count      - / =   Speed      V   Vectors      B   Ranges      T   Slow      P   Freeze      R   Reset      Esc   Menu",0,668,nil,1280)
end

return Lab
