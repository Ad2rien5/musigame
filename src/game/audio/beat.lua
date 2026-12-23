-- All times are source seconds. No independent metronome or playback pitch.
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
    while beats[i+1] and beats[i+1]<=t do i=i+1 end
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
    self.strong=i>0 and (i%4==1 or self.bands[1]>0.54 or self.energy>0.72)
    local period=math.min(1,i>0 and beats[i+1] and beats[i+1]-beats[i] or 0.5)
    local phase=i>0 and (t-beats[i])/period or 1
    self.pulse=0.5+0.5*math.cos(math.pi*math.min(1,phase/0.48))
    local target=tempoSpeed(self.bpm)
    if chart.levels then
        local gain=self.bpm>0 and 0.84+0.36*self.energy or 0.55+0.95*self.energy
        if self.section=="breakdown" then gain=gain*0.68
        elseif self.section=="intro" then gain=gain*0.85
        elseif self.section=="drop" then gain=gain*1.14 end
        target=self.energy<0.015 and 0.45 or target*gain
    end
    target=math.max(0.45,math.min(1.8,target))
    -- Reach 95% of the new cruising speed in 800 ms, independently of FPS.
    if not self.started or t<self.started then self.base=target end
    self.started=t
    self.base=self.base+(target-self.base)*(1-math.exp(-3.75*dt))
    self.speed=math.min(2,self.base*(1+(self.strong and 0.35 or 0.20)*self.pulse))
end

function Beat:offset(t)
    local i=self.index
    while i>0 and self.beats[i]>t do i=i-1 end
    while self.beats[i+1] and self.beats[i+1]<=t do i=i+1 end
    local prev,nextTime=self.beats[i],self.beats[i+1]
    if nextTime and (not prev or nextTime-t<t-prev) then return t-nextTime end
    if prev then return t-prev end
end
return Beat
