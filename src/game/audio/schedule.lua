local Boss=require("ai.boss")

-- Choose a beat first. The Director may change the pattern, never the clock.
return function(chart)
    if chart.authored then return chart.list end
    local events=chart.boss and Boss.events(chart) or chart.list
    local beats=chart.beats or {}
    if not chart.sync or #beats<4 then return events end
    local result={}
    local function add(template,i)
        local event={}
        for k,v in pairs(template) do event[k]=v end
        event.time,event.beat=beats[i],i
        result[#result+1]=event
    end
    local stop=chart.duration-(chart.boss and 35 or 0)
    local i,section,source=1,1,1
    while beats[i] and beats[i]<math.max(0.6,chart.list[1].time) do i=i+1 end
    local sections=chart.sections or {}
    while beats[i] and beats[i]<stop do
        local time=beats[i]
        while sections[section+1] and sections[section+1].time<=time do section=section+1 end
        local kind=sections[section] and sections[section].kind
        while chart.list[source+1] and chart.list[source+1].time<=time do source=source+1 end
        local template=chart.list[source]
        add(template,i)
        local event=result[#result]
        if event.pattern=="gate" and #result%2==0 then event.pattern="tunnel" end
        local period=(beats[i+1] or time+0.5)-time
        local step=4
        if kind=="intro" or kind=="breakdown" then step=8
        elseif kind=="drop" and period>=0.4 then step=2 end
        while beats[i+step] and beats[i+step]-time<0.78 and step<8 do step=step*2 end
        i=i+step
    end
    if chart.boss then
        local patterns={spiral={},hunt={},final={}}
        for _,e in ipairs(events) do
            local phase=patterns[e.phase]
            if phase then phase[#phase+1]=e end
        end
        local first=1
        for _,range in ipairs({{"spiral",30,20},{"hunt",20,10},{"final",10,2}}) do
            local bank=patterns[range[1]]
            local startAt,endAt=chart.duration-range[2],chart.duration-range[3]
            while beats[first] and beats[first]<startAt do first=first+1 end
            local n=1
            while #bank>0 and beats[first] and beats[first]<endAt-0.1 do
                local e=bank[(n-1)%#bank+1]
                add(e,first)
                local last=result[#result]
                last.duration=math.min(e.duration,chart.duration-2-last.time)
                local span=(beats[first+2] or beats[first]+1)-beats[first]
                first=first+(span<0.6 and 8 or span<1.3 and 4 or 2)
                n=n+1
            end
        end
    end
    return result
end
