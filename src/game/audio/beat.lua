-- All times are source seconds. No independent metronome or playback pitch.
local maxSpeed=require('config.balance').maxSpeed
local Beat={}
Beat.__index=Beat
local emptySections={}
local empty={0,0,0}

function Beat.new(chart)
    return setmetatable({chart=chart,beats=chart.beats or {},index=0,speed=1,
        base=1,section='intro',energy=0,bands=empty,pulse=0,bpm=chart.bpm or 0,eta=math.huge},Beat)
end

local function tempo(beats,i)
    local j=math.max(1,i-3)
    if i<=j or not beats[i] then return 0 end
    return 60*(i-j)/(beats[i]-beats[j])
end

local function pointAt(points,t)
    local lo,hi=0,#points+1
    while hi-lo>1 do
        local mid=math.floor((hi+lo)/2)
        if points[mid].time<=t then lo=mid else hi=mid end
    end
    return points[lo],points[hi]
end

local function tempoSpeed(bpm)
    if bpm<=0 then return 1 end
    if bpm<=80 then return 0.65 end
    if bpm<=100 then return 0.65+(bpm-80)*0.01 end
    if bpm<=120 then return 0.85+(bpm-100)*0.0075 end
    return math.min(1.6,1+(bpm-120)*0.01)
end

function Beat:update(t,dt)
    local beats,i=self.beats,self.index
    if i>0 and beats[i]>t then i=0 end
    while beats[i+1] and beats[i+1]<=t+1e-8 do i=i+1 end
    local frame=1+math.floor(t*25)
    local chart=self.chart
    self.energy=chart.levels and chart.levels[frame] or 0
    self.bands=chart.bands and chart.bands[frame] or empty
    self.index=i
    self.eta=(beats[i+1] or math.huge)-t
    self.bpm=chart.bpm or tempo(beats,math.min(#beats,math.max(2,i+1)))
    self.upcoming=chart.bpm or tempo(beats,math.min(#beats,i+4))
    if chart.tempos then
        local point=pointAt(chart.tempos,t)
        local nextPoint=pointAt(chart.tempos,t+1.5)
        self.confidence=point and point.confidence or 0
        self.bpm=point and point.bpm or chart.bpm or 0
        self.upcoming=nextPoint and nextPoint.bpm or self.bpm
    end
    local section,following=pointAt(chart.sections or emptySections,t)
    self.section=section and section.kind or "play"
    self.nextSection=following and following.kind
    self.untilNext=following and following.time-t or math.huge
    self.dropSoon=self.nextSection=="drop" and self.untilNext<=120/math.max(60,self.bpm)
    local ahead=frame+math.floor(math.min(1,self.eta)*25)
    self.nextBass=chart.bands and chart.bands[ahead] and chart.bands[ahead][1] or 0
    self.nextEnergy=chart.levels and chart.levels[ahead] or 0
    self.rising=self.bpm>0 and self.upcoming>self.bpm*1.08 and self.eta<0.6
    local rest=pointAt(chart.rests or emptySections,t)
    self.frozen=rest~=nil and t<rest.stop
    self.thawing=rest~=nil and not self.frozen and t<rest.stop+0.15
    local accent=chart.accents and chart.accents[i]
    if self.lastBeat~=i then
        self.lastBeat=i
        local k=i>0 and math.floor(beats[i]*25)+1 or 1
        local bands=chart.bands or emptySections
        local before,now,after=bands[k-1] or empty,bands[k] or empty,bands[k+1] or empty
        local best,band=-1,1
        for j=1,3 do
            local rise=math.max(now[j],after[j])-before[j]
            if rise>best then best,band=rise,j end
        end
        self.band=accent and accent.band or ({"bass","mid","high"})[band]
        self.strength=accent and accent.strength or math.min(1,math.max(0,best)+0.4*now[band])
        self.strong=i>0 and (self.strength>=0.55 or (not accent and i%4==1))
    end
    local period=math.min(1,i>0 and beats[i+1] and beats[i+1]-beats[i] or 0.5)
    local phase=i>0 and (t-beats[i])/period or 1
    self.phase=phase
    self.pulse=math.max(0,math.min(1,(0.6-phase)/0.4))
    local target=tempoSpeed(self.bpm)
    if chart.levels then
        local gain=self.bpm>0 and 0.84+0.36*self.energy or 0.55+0.95*self.energy
        if self.section=="breakdown" then gain=gain*0.68
        elseif self.section=="intro" then gain=gain*0.85
        elseif self.section=="drop" then gain=gain*1.14 end
        target=self.energy<0.015 and 0.45 or target*gain
    end
    target=section and section.speed or math.max(0.45,math.min(1.8,target))
    if chart.survival then target=math.min(1.65,target) end
    -- Reach 95% of the new cruising speed in 800 ms, independently of FPS.
    if not self.started or t<self.started then self.base=target end
    self.started=t
    self.base=self.base+(target-self.base)*(1-math.exp(-3.75*dt))
    local peak=self.strong and 2.8 or 2.2
    local kick=0.25
    if i==0 or phase>1 then kick=1
    elseif phase<0.2 then kick=peak
    elseif phase<0.5 then kick=0.8+(peak-0.8)*(0.5-phase)/0.3
    elseif phase<0.6 then kick=0.25+5.5*(0.6-phase) end
    self.speed=math.min(chart.survival and maxSpeed or 3,self.base*kick)
    if self.frozen then self.speed,self.pulse=0,0 end
    self.motion=(self.motion or 0)+dt*self.speed
end

function Beat:offset(t)
    local i=self.index
    while i>0 and self.beats[i]>t+1e-8 do i=i-1 end
    while self.beats[i+1] and self.beats[i+1]<=t+1e-8 do i=i+1 end
    local prev,nextTime=self.beats[i],self.beats[i+1]
    if nextTime and (not prev or nextTime-t<t-prev) then return t-nextTime end
    if prev then return t-prev end
end
return Beat
