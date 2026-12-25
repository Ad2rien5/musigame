local Arena=require("arena")
local Tracks=require("audio.tracks")
local Lesson={}
local steps={
    {"Movement","Move into the mint circle with WASD or arrows. Hold Shift inside it.","cipher",12,12},
    {"Feel the beat","Watch the rain jump on each beat. Move through the slow gaps.","cipher",31,9},
    {"Tempo change","Same shots, two tempos. Watch how far they travel.","king",10,6},
    {"Perfect Dash","Press Space when the circles meet to clear nearby shots.","cipher",32,12},
    {"Overdrive","Dash on beat to reach 100% charge. Press E to slow the rain.","cipher",49,12},
    {"Parry","Dash within 60 ms of the beat. Send pink shots back to the shield.","cipher",70,12}
}

function Lesson.close(s)
    local l=s.lesson
    if not l then return end
    s.track.source:stop()
    s.track,s.lesson,s.arena=l.original,nil,nil
end

local function begin(s,index,fast)
    local l=s.lesson
    local step=steps[index]
    s.track.source:stop()
    local id=step[3]
    if not l.cache[id] then l.cache[id]=Tracks.demo(id) end
    s.track=l.cache[id]
    local track=s.track
    local from=fast and 118 or step[4]
    l.index,l.fast,l.start,l.length=index,fast,from,step[5]
    l.title,l.hint,l.success=step[1],step[2],nil
    local events=track.events
    local chart={list={},beats=events.beats,bpm=events.bpm,tempos=events.tempos,
        levels=events.levels,bands=events.bands,rests=events.rests,sections=events.sections}
    if index==2 or index==3 or index==5 then
        local first
        for i,time in ipairs(events.beats) do
            if time>=from and time<from+l.length then
                first=first or i
                if (i-first)%4==0 then
                    table.insert(chart.list,{time=time,type="straight",pattern="rain",
                        parameters={speed=150,bullet_count=11},intensity=0.55,duration=6})
                end
            end
        end
    end
    local a=Arena.new(chart,"Normal",false,false)
    s.arena=a
    a.training,a.time=true,from
    if index==5 then a.charge=85 end
    if index==6 then a.phase,a.remaining="hunt",l.length end
    a:update(from)
    track.source:setVolume(s.volume/100)
    track.source:seek(from)
    assert(track.source:play(),"Tutorial audio unavailable")
end

function Lesson.open(s,automatic)
    local cache={}
    if s.track.id and s.track.tempo then cache[s.track.id]=s.track end
    s.lesson={original=s.track,cache=cache,automatic=automatic}
    s.state="tutorial"
    begin(s,1)
end

function Lesson.next(s)
    if s.lesson.index==#steps then return true end
    begin(s,s.lesson.index+1)
end

-- Slow practice targets use the real collision, clear and reflection paths.
local function targets(a)
    local p=a.player
    local shots={}
    for i=1,8 do
        local angle=i*math.pi/4
        local u,v=math.cos(angle),math.sin(angle)
        shots[i]={x=p.x+76*u,y=p.y+76*v,vx=-18*u,vy=-18*v,size=7}
    end
    a.groups={{event={},pattern="burst",start=a.time,stop=a.time+1.6,manager={enemys=shots}}}
end

function Lesson.update(s)
    local a,l=s.arena,s.lesson
    local source=s.track.source
    assert(source:isPlaying(),"Tutorial audio interrupted")
    local time=source:tell("seconds")
    a:update(time)
    local i,p=l.index,a.player
    local elapsed=a.time-l.start
    if i==6 then a.remaining=l.length-elapsed end
    if (i==4 or i==6) and not l.success and not a.groups[1] then targets(a) end
    if i==5 and a.drive>0 then l.usedDrive=true end
    local done=(i==1 and p.focus and (p.x-860)^2+(p.y-360)^2<45^2)
        or (i==2 and elapsed>=8)
        or (i==3 and l.fast and elapsed>=5)
        or (i==4 and a.cleared>0)
        or (i==5 and l.usedDrive)
        or (i==6 and a.shield<100)
    if done and not l.success then l.success=a.time end
    if l.success then
        if a.time-l.success>=(i==5 and 3 or 0.9) then return Lesson.next(s) end
    elseif elapsed>=l.length then
        begin(s,i,i==3)
    end
end

function Lesson.draw(s)
    local l=s.lesson
    local g=love.graphics
    local label=require("front.menu").label
    local mint={0.33,0.96,0.85}
    if l.index==1 then
        g.setColor(mint)
        g.circle("line",860,360,45)
        label(14,"SHIFT",810,352,mint,100)
    end
    local tag=l.index==3 and (l.fast and "   /   FAST" or "   /   SLOW") or ""
    g.setColor(0.035,0.045,0.105,0.94)
    g.rectangle("fill",240,522,800,123,14)
    label(19,string.format("%02d / 06     %s%s",l.index,l.title,tag),240,535,mint,800)
    label(16,l.success and "Good timing!  Moving on..." or l.hint,240,571,nil,800)
    label(14,"Enter   Skip step      /      Esc   Exit training",240,605,{0.7,0.72,0.88},800)
    for i=1,6 do
        g.setColor(i<=l.index and mint or {0.26,0.25,0.38})
        g.rectangle("fill",397+(i-1)*82,634,76,3)
    end
end
return Lesson
