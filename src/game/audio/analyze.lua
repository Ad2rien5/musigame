-- Sample short windows to identify loud attacks and changes in brightness.
return function(sound)
    local rate,channels = sound:getSampleRate(),sound:getChannelCount()
    local frames = sound:getSampleCount()
    local windows, peak = {},0
    local stride = math.max(1,math.floor(rate/8000))
    local width = math.floor(rate*0.05)
    for start=0,frames-1,width do
        local sum,delta,prev,n = 0,0,0,0
        for i=start,math.min(start+width,frames)-1,stride do
            local sample = sound:getSample(i,1)
            if channels == 2 then sample = (sample+sound:getSample(i,2))/2 end
            sum,delta = sum+sample*sample,delta+math.abs(sample-prev)
            prev,n = sample,n+1
        end
        local rms = math.sqrt(sum/n)
        peak = math.max(peak,rms)
        windows[#windows+1] = {time=start/rate,rms=rms,bright=delta/n/(rms+0.00001)}
    end
    assert(peak > 0.00001, "Silent track")
    local list,last,average = {},-10,0
    for _,w in ipairs(windows) do
        local level,gap = w.rms/peak,w.time-last
        local attack = w.rms > 1.4*average
        if level > 0.05 and gap >= 1.5 and (attack or gap >= 4) then
            local mode = "arrive"
            if level > 0.8 then mode = "explode"
            elseif w.bright > 0.65 then mode = "wander"
            elseif level > 0.48 then mode = "seek"
            elseif attack then mode = "pursuit" end
            list[#list+1] = {time=w.time,type=mode,intensity=level,
                parameters={bullet_count=5+math.floor(21*level),speed=100+160*level}}
            last = w.time
        end
        average = 0.85*average+0.15*w.rms
    end
    return list
end
