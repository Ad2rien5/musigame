local Boss=require("ai.boss")

-- Choose a beat first. The Director may change the pattern, never the clock.
return function(chart)
    local duration=chart.bossEnd or chart.duration
    local sourceChart=chart
    if duration~=chart.duration then sourceChart=setmetatable({duration=duration},{__index=chart}) end
    local events=chart.boss and Boss.events(sourceChart) or chart.list
    local beats=chart.beats or {}
    if not chart.sync or #beats<4 then return events end
    local result={}
    local function add(template,i)
        local event={}
        for k,v in pairs(template) do event[k]=v end
        event.time,event.beat=beats[i],i
        result[#result+1]=event
    end
    local stop=duration-(chart.boss and 35 or 0)
    local i,section,source=1,1,1
    while beats[i] and beats[i]<math.max(chart.survival and 1 or 0.6,chart.list[1].time) do i=i+1 end
    local sections=chart.sections or {}
    while beats[i] and beats[i]<stop do
        local time=beats[i]
        while sections[section+1] and sections[section+1].time<=time do section=section+1 end
        local kind=sections[section] and sections[section].kind
        while chart.list[source+1] and chart.list[source+1].time<=time do source=source+1 end
        local template=chart.list[source]
        add(template,i)
        local event=result[#result]
        event.phrase=sections[section] and sections[section].phrase
        if event.pattern=="gate" and #result%2==0 then event.pattern="tunnel" end
        local period=(beats[i+1] or time+0.5)-time
        local step=4
        if kind=="intro" or kind=="breakdown" then step=chart.survival and 5 or 8
        elseif kind=="drop" and period>=0.4 then step=2 end
        while beats[i+step] and beats[i+step]-time<0.78 and step<8 do step=step*2 end
        i=i+step
    end
    -- Sparse beat grids must not leave audible, onset-rich passages empty.
    if chart.survival then
        local filled,previous={},0
        local cursor=1
        for n=1,#result+1 do
            local limit=result[n] and result[n].time or stop
            while chart.list[cursor] and chart.list[cursor].time<limit do
                local e=chart.list[cursor]
                if e.time-previous>=3 and limit-e.time>=1 then
                    filled[#filled+1]=e
                    previous=e.time
                end
                cursor=cursor+1
            end
            if result[n] then filled[#filled+1]=result[n];previous=limit end
        end
        result=filled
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
            local startAt,endAt=duration-range[2],duration-range[3]
            while beats[first] and beats[first]<startAt do first=first+1 end
            local n=1
            while #bank>0 and beats[first] and beats[first]<endAt-0.1 do
                local e=bank[(n-1)%#bank+1]
                add(e,first)
                local last=result[#result]
                last.duration=math.min(e.duration,duration-2-last.time)
                local span=(beats[first+2] or beats[first]+1)-beats[first]
                first=first+(span<0.6 and 8 or span<1.3 and 4 or 2)
                n=n+1
            end
        end
    end
    return result
end
