-- All times are source seconds. No independent metronome or playback pitch.
local Beat={}
Beat.__index=Beat
local empty={0,0,0}

function Beat.new(chart)
    return setmetatable({chart=chart,beats=chart.beats or {},index=0,speed=1,
        energy=0,bands=empty,pulse=0,bpm=chart.bpm or 0,eta=math.huge},Beat)
end

local function tempo(beats,i)
    local j=math.max(1,i-3)
    if i<=j or not beats[i] then return 0 end
    return 60*(i-j)/(beats[i]-beats[j])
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
    self.upcoming=tempo(beats,math.min(#beats,i+4))
    local ahead=frame+math.floor(math.min(1,self.eta)*25)
    self.nextBass=chart.bands and chart.bands[ahead] and chart.bands[ahead][1] or 0
    self.nextEnergy=chart.levels and chart.levels[ahead] or 0
    self.rising=self.bpm>0 and self.upcoming>self.bpm*1.08 and self.eta<0.6
    self.strong=i>0 and (i%4==1 or self.bands[1]>0.54 or self.energy>0.72)
    local period=math.min(1,i>0 and beats[i+1] and beats[i+1]-beats[i] or 0.5)
    local phase=i>0 and (t-beats[i])/period or 1
    self.pulse=0.5+0.5*math.cos(math.pi*math.min(1,phase/0.75))
    local floorSpeed=chart.levels and self.energy<0.055 and 0.55 or 0.70
    local target=floorSpeed+((self.strong and 1.75 or 1.45)-floorSpeed)*self.pulse
    if i==0 or (phase>1 and self.energy>0.12) then target=1 end
    self.speed=self.speed+(target-self.speed)*(1-math.exp(-45*dt))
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
