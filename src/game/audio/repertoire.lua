-- Only these exact mixes share the following timing maps. Times are source seconds.
local maps={
    ["3c5d4572bc50aa5c72b7284ab38f313418fdccb4729d69ba712108899244f20b"]={
        name="Imagine Dragons / Believer",genre="Rock",preview=43,bpm=125,
        anchors={0.37,56.05,117.49,171.25,200.05},
        parts={{0,"intro","burst",.65,2},{8,"intro","rain",.8,4},
            {38.7,"build","spiral",1.24,3},{54,"breakdown","rest",.4},
            {56,"drop","ring",1.85,2},{86.6,"intro","rain",.82,4},
            {102,"build","spiral",1.32,3},{115.5,"breakdown","rest",.4},
            {117.4,"drop","burst",1.8,2},{148,"breakdown","rain",.57,4},
            {155.8,"build","spiral",1.26,3},{169.3,"breakdown","rest",.4},
            {171.2,"finale","ring",1.95,2},{199,"breakdown","rest",.4}}},
    ["7ae13d93c8721a3633faf33b6e883b6ce681a5af39cd5a6149f419ae4f62af7a"]={
        name="AC/DC / Thunderstruck",genre="Rock",preview=20,bpm=133,
        anchors={.75,29.48,54.27,65.06,108.22,112.27,190.35,230.87,280.31,289.3},
        parts={{0,"intro","rain",.54,4},{13,"build","ring",1.03,4},
            {29.45,"drop","burst",1.57,2},{54.24,"breakdown","wall",.65,6},
            {65,"build","ai",1.1,4},{108.2,"drop","crossfire",1.64,3},
            {124,"build","ai",1.14,4},{159,"drop","burst",1.72,2},
            {190.3,"build","tunnel",1.32,4},{209,"breakdown","ring",.85,4},
            {230.8,"drop","crossfire",1.65,3},{260,"finale","spiral",1.81,3},
            {280.3,"breakdown","rain",.55,5},{289,"breakdown","rest",.4}}},
    ["ac655a2e52e3349c8960572eb88aa0a955a7667b9109e6d085e8cab9b0fa366c"]={
        name="Tarkan / Şımarık",genre="Pop",preview=39,bpm=97.1,
        anchors={1.45,50.91,63.28,105.32,117.68,157.27,179.57,188.84},
        pairs={52.48,62.37,104.43,114.32,158.85,168.74,178.66},
        parts={{0,"intro","tunnel",.78,4},{20,"build","rain",1,3},
            {41,"drop","ring",1.58,2},{63.2,"intro","tunnel",.85,4},
            {73,"build","wall",1,4},{95,"drop","ring",1.6,2},
            {117,"build","rain",1.13,3},{137,"intro","tunnel",.85,4},
            {149,"finale","ring",1.65,2},{187,"breakdown","rest",.4}}}
}

return function(id,duration,rests)
    local map=maps[id]
    if not map then return end
    local beats,sections,events={},{},{}
    -- Interpolate between landmarks to follow live tempo drift.
    for i,start in ipairs(map.anchors) do
        local stop=map.anchors[i+1] or duration
        local n=math.floor((stop-start)*map.bpm/60+.5)
        for j=0,n-1 do beats[#beats+1]=start+j*(stop-start)/n end
    end
    -- Each pair replaces the surrounding grid with its two audible onsets.
    for _,hit in ipairs(map.pairs or {}) do
        for i=#beats,1,-1 do
            if beats[i]>hit-.4 and beats[i]<hit+.68 then table.remove(beats,i) end
        end
        beats[#beats+1]=hit
        beats[#beats+1]=hit+.31
    end
    table.sort(beats)
    for _,part in ipairs(map.parts) do
        sections[#sections+1]={time=part[1],kind=part[2],speed=part[4]}
    end
    local function wave(t,pattern,count,energy)
        events[#events+1]={time=t,pattern=pattern,type=pattern=="ai" and "seek" or "straight",
            intensity=math.min(1,energy*.6),duration=pattern=="ai" and 3 or 4.5,
            warning=.55,phase=t>=duration-30 and "final" or nil,
            parameters={bullet_count=count,speed=pattern=="ai" and 120 or 172}}
    end
    local section,first=1,1
    for i,t in ipairs(beats) do
        while sections[section+1] and sections[section+1].time<=t do
            section,first=section+1,i
        end
        local part=map.parts[section]
        local pattern=part[3]
        local skip=t<.6 or t>duration-2 or pattern=="rest"
        for _,hit in ipairs(map.pairs or {}) do
            if t>hit-1 and t<hit+1 then skip=true end
        end
        if not skip and (i-first)%part[5]==0 then
            local count=({ai=4,tunnel=18,wall=16,crossfire=12})[pattern] or (part[4]<1 and 6 or 10)
            wave(t,pattern,count,part[4])
            events[#events].beat=i
        end
    end
    for _,hit in ipairs(map.pairs or {}) do
        rests[#rests+1]={time=hit-.32,stop=hit}
        wave(hit,"burst",6,1.8)
        wave(hit+.31,"burst",6,1.8)
    end
    table.sort(rests,function(a,b) return a.time<b.time end)
    table.sort(events,function(a,b) return a.time<b.time end)
    return {events=events,beats=beats,sections=sections,bpm=map.bpm,boss=true,tempos={}},map
end
