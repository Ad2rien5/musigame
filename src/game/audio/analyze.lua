-- Ten millisecond energy envelopes. Separate bass and treble with two
-- one-pole filters before tracking positive energy changes in each band.
local function features(sound,progress,genre,visualOnly)
    local rate,channels=sound:getSampleRate(),sound:getChannelCount()
    local frames=sound:getSampleCount()
    local stride=math.max(1,math.floor(rate/12000))
    local bass=1-math.exp(-2*math.pi*180*stride/rate)
    local mid=1-math.exp(-2*math.pi*2300*stride/rate)
    local windows,peak={},0
    local low,body=0,0
    local weights=({Rock={1.5,0.65,1.3},Metal={1.6,0.5,1.35},Rap={1.75,0.45,1.1},EDM={1.6,0.6,1.15}})[genre] or {1.25,0.85,1.15}
    local sample,spectrum=require('audio.spectrum')()
    local prev={0,0,0}
    for k=0,math.ceil(frames*100/rate)-1 do
        local first,last=math.floor(k*rate/100),math.min(frames,math.floor((k+1)*rate/100))
        local l,m,h,n,energy=0,0,0,0,0
        for i=first,last-1,stride do
            local x=sound:getSample(i,1)
            if channels==2 then
                local y=sound:getSample(i,2)
                if math.abs(y)>math.abs(x) then x=y end
            end
            if not visualOnly then sample(x) end
            low=low+bass*(x-low)
            body=body+mid*(x-body)
            l,m,h=l+low^2,m+(body-low)^2,h+(x-body)^2
            energy,n=energy+x*x,n+1
        end
        local b={math.sqrt(l/n),math.sqrt(m/n),math.sqrt(h/n)}
        local flux=0
        for j=1,3 do flux=flux+weights[j]*math.max(0,b[j]-prev[j]) end
        prev=b
        if not visualOnly then flux=flux+.38*spectrum() end
        local rms=math.sqrt(energy/n)
        peak=math.max(peak,rms)
        windows[k+1]={time=k/100,rms=rms,flux=flux,bands=b}
        if progress and k%500==0 then progress(0.1+0.7*first/frames) end
    end
    assert(peak>0.00001,"Silent track")
    return windows,peak
end

local function rhythm(w,peak)
    local attacks,impulses={},{}
    local avg,last=0,-1
    for i,f in ipairs(w) do
        if f.flux>math.max(peak*0.08,avg*2.2) and f.time-last>=0.15 then
            attacks[#attacks+1]=f.time
            impulses[i]=f.flux
            last=f.time
        end
        avg=avg*0.95+f.flux*0.05
    end
    if #attacks<4 then return nil,attacks end
    local best,period=0,0
    -- Autocorrelation of onset impulses, allowing one frame of jitter.
    for lag=33,100 do
        local score=0
        for i,v in pairs(impulses) do
            score=score+v*((impulses[i+lag] or 0)+0.6*((impulses[i+lag-1] or 0)+(impulses[i+lag+1] or 0)))
        end
        -- A triplet at 180 BPM aligns exactly at 100 frames. Prefer
        -- its fundamental over the longer lag when both correlate well.
        score=score/math.sqrt(lag)
        if score>best then best,period=score,lag end
    end
    if best==0 then return nil,attacks end
    local gaps,total=0,0
    for i in pairs(impulses) do
        for j=period-1,period+1 do
            if impulses[i+j] then total,gaps=total+j,gaps+1 end
        end
    end
    if gaps<#attacks*0.35 then return nil,attacks end
    return math.max(60,math.min(180,math.floor(6000*gaps/total+0.5))),attacks,math.min(1,gaps/#attacks)
end

-- Estimate local tempo every two seconds from overlapping eight-second windows.
local function timeline(w,peak)
    local tempos,sections,signatures={},{},{}
    local last,previous,lastReliable
    for i=1,#w,200 do
        local window,sum={},0
        for j=math.max(1,i-400),math.min(#w,i+399) do window[#window+1]=w[j] end
        local bpm,_,confidence=rhythm(window,peak)
        local endAt=math.min(i+199,#w)
        for j=i,endAt do sum=sum+w[j].rms end
        local energy=sum/(endAt-i+1)/peak
        local t=w[i].time
        if bpm then lastReliable=t end
        if energy>.04 and last and last>0 then
            if not bpm and t-(lastReliable or -10)<=4 then bpm=last
            elseif not bpm then bpm=0
            elseif math.abs(bpm*2-last)<4 then bpm=bpm*2
            elseif math.abs(bpm/2-last)<2 then bpm=bpm/2 end
        end
        bpm=bpm or 0
        if not last or math.abs(bpm-last)>2 then
            tempos[#tempos+1]={time=t,bpm=bpm,confidence=confidence or 0}
            last=bpm
        end
        local kind
        if t<6 then kind="intro"
        elseif t>#w/100-12 then kind="finale"
        elseif energy<0.18 then kind="breakdown"
        elseif energy>0.52 or (energy>0.32 and energy>previous*1.6) then kind="drop"
        else kind="build" end
        if not sections[1] or sections[#sections].kind~=kind then
            local sig={energy,0,0,0}
            for j=i,endAt do
                for band=1,3 do sig[band+1]=sig[band+1]+w[j].bands[band]/peak/(endAt-i+1) end
            end
            local phrase
            for k,prior in ipairs(signatures) do
                local distance=0
                for n=1,4 do distance=distance+(prior[n]-sig[n])^2 end
                if distance<.008 then phrase=k;break end
            end
            if not phrase then signatures[#signatures+1]=sig;phrase=#signatures end
            sections[#sections+1]={time=t,kind=kind,phrase=phrase}
        end
        previous=energy
    end
    return tempos,sections
end

-- Follow the local beat grid. Keep off-grid transients in the band data,
-- but do not grant them another dash window.
local function grid(w,attacks,tempos)
    local beats,marker={},1
    local nextTime
    for _,time in ipairs(attacks) do
        while tempos[marker+1] and tempos[marker+1].time<=time do marker=marker+1 end
        local bpm=tempos[marker].bpm
        local period=bpm>0 and 60/bpm or nil
        local last=beats[#beats]
        if not period then
            nextTime=nil
            if not last or time-last>=0.28 then beats[#beats+1]=time end
        elseif not nextTime or time-nextTime>period*2 then
            if not last or time-last>period*0.6 then
                beats[#beats+1]=time
                nextTime=time+period
            end
        elseif time>=nextTime-0.18*period then
            while nextTime<time-0.5*period do
                local index=math.floor(nextTime*100+0.5)+1
                if w[index] and w[index].rms>0.001 then beats[#beats+1]=w[index].time end
                nextTime=nextTime+period
            end
            if math.abs(time-nextTime)<=period*0.18 then
                beats[#beats+1]=time
                nextTime=time+period
            end
        end
    end
    return beats
end

local function choices(f,level,attack,bpm)
    local b=f.bands
    if not attack or level<0.24 then return {"arrive","cohesion","rain"} end
    if b[3]>b[1] and b[3]>b[2] then return {"rain","wander","spiral"} end
    if f.flux>f.rms*1.1 and level>0.55 then return {"pursuit","laser","burst"} end
    if b[1]>b[2] then return {"burst","ring","crossfire"} end
    if level>0.65 then return {"spiral","crossfire","seek"} end
    if bpm then return {"alignment","wall","rain"} end
    return {"seek","arrive","wander"}
end

local patterns={burst=true,ring=true,spiral=true,laser=true,crossfire=true,rain=true,wall=true}
local function analyze(sound,progress,visualOnly,genre)
    local w,peak=features(sound,progress,genre,visualOnly)
    local levels,bands={},{}
    local maxima={0.00001,0.00001,0.00001}
    for _,frame in ipairs(w) do
        for j=1,3 do maxima[j]=math.max(maxima[j],frame.bands[j]) end
    end
    for i=1,#w,4 do
        local b,level={0,0,0},0
        for k=i,math.min(i+3,#w) do
            level=math.max(level,w[k].rms/peak)
            for j=1,3 do b[j]=math.max(b[j],w[k].bands[j]/maxima[j]) end
        end
        levels[#levels+1],bands[#bands+1]=level,b
    end
    -- Look ahead in the decoded audio so the whole rest can freeze, including its start.
    local rests,first={},nil
    for i=1,#w+1 do
        if w[i] and w[i].rms<math.min(0.0005,peak*0.008) then
            first=first or i
        elseif first then
            if i-first>=25 then rests[#rests+1]={time=(first-1)/100,stop=(i-1)/100} end
            first=nil
        end
    end
    if visualOnly then return levels,bands,rests end
    local bpm,attacks=rhythm(w,peak)
    local tempos,sections=timeline(w,peak)
    local beats=grid(w,attacks,tempos)
    local events,last,prev={},-10
    local nextBeat,marker=1,1
    for _,f in ipairs(w) do
        local attack=beats[nextBeat]==f.time
        if attack then nextBeat=nextBeat+1 end
        local level,gap=f.rms/peak,f.time-last
        if level>0.05 and gap>=1.499 and (attack or gap>=4) then
            while tempos[marker+1] and tempos[marker+1].time<=f.time do marker=marker+1 end
            local localBpm=tempos[marker].bpm
            local options=choices(f,level,attack,bpm)
            if attack and localBpm>=135 then
                table.insert(options,1,level>.55 and "crossfire" or "spiral")
            elseif attack and localBpm>0 and localBpm<95 then
                table.insert(options,1,level>.55 and "ring" or "rain")
            end
            -- Rotate musically compatible alternatives when a section repeats.
            if bpm then
                options[#options+1]="alignment"
                options[#options+1]="wall"
            end
            if level>0.65 then
                options[#options+1]="spiral"
                options[#options+1]="crossfire"
            end
            local pick,best=nil,-math.huge
            for index,kind in ipairs(options) do
                local score=-index
                for back=1,6 do
                    local prior=events[#events-back+1]
                    if prior and (prior.pattern=="ai" and prior.type or prior.pattern)==kind then
                        score=score-(8-back)
                    end
                end
                if kind~=prev and score>best then pick,best=kind,score end
            end
            local pattern=patterns[pick] and pick or "ai"
            events[#events+1]={time=f.time,type=pattern=="ai" and pick or "straight",
                pattern=pattern,intensity=level,duration=3.2,
                parameters={bullet_count=6+math.floor(18*level),speed=105+140*level}}
            prev,last=pick,f.time
        end
    end
    assert(#events>0,"No audible events")
    return events,bpm,beats,levels,bands,tempos,sections,rests
end

return analyze
