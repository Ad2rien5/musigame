local Boss={}
local phases={
    {35,"intro"},{30,"spiral"},{20,"hunt"},{10,"final"},{2,"defeated"}
}
function Boss.phase(t,duration)
    local left=duration-t
    for i=#phases,1,-1 do
        if left<=phases[i][1] then return phases[i][2],left end
    end
end

-- Schedule each phase ahead of time so the arena can warn before firing.
function Boss.events(chart)
    local list={}
    local start=chart.duration-35
    for _,e in ipairs(chart.list) do
        if e.time<start then list[#list+1]=e end
    end
    local function add(offset,pattern,n,speed,lifetime)
        local at=start+offset
        if chart.snapBoss and not chart.sync then
            local nearest=0.45
            for _,beat in ipairs(chart.beats) do
                if math.abs(beat-start-offset)<nearest then
                    at,nearest=beat,math.abs(beat-start-offset)
                end
            end
        end
        local phase=Boss.phase(at,chart.duration)
        local pursuit=pattern=="pursuit"
        list[#list+1]={time=at,type=pursuit and "pursuit" or "straight",
            pattern=pursuit and "ai" or pattern,parameters={bullet_count=n,speed=speed},
            intensity=0.9,duration=math.min(lifetime,chart.duration-2-at),
            direction=offset*0.77,phase=phase,warning=0.8}
    end
    for t=5,13,2 do add(t,"spiral",30,180+t*3,3.8) end
    for t=15,23,4 do
        add(t,"pursuit",5,160,2.9)
        add(t+1.5,"laser",1,200,0.4)
    end
    add(25,"burst",28,195,4)
    add(26,"wall",19,270,5)
    add(28,"spiral",36,230,4)
    add(30,"laser",1,180,0.4)
    add(31,"burst",28,230,2)
    return list
end
return Boss
