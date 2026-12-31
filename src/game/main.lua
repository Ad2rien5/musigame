-- The compiler of LuaJIT in LÖVE 11.5 crashed about once in 50 designs on Linux. On a Mac
-- LÖVE keeps it off anyway, and the game is fast enough without it. Never turn it on.
if jit then
    jit.off()
end
local Tracks=require("audio.tracks")
local FX=require("audio.fx")
local Menu=require("front.menu")
local Screen=require("front.screen")
local View=require("front.arena_view")
local Lab=require("front.lab")
local Arena=require("arena")
local Library=require("library")
local Lesson=require("tutorial")
local Sync=require("front.sync")
local Profile=require("profile")
local Run=require("music_run.controller")
local System=require("system")
local Score=require("music_run.score")
-- The screens around the game. Each one draws itself and turns keys and clicks into actions.
local screens={menu=require("front.home"),songs=require("front.songs"),tour=require("front.map"),settings=require("front.settings")}
local Making=require("front.making")
local Pad=require("front.pad")
local Comfort=require("front.comfort")
local s={state="menu",focus=1,choice=1}
local function stopPreview()
    if s.preview then s.preview:stop() end
    s.preview=nil
end

local function preview(entry)
    stopPreview()
    local source=s.track.source
    if entry then
        if entry.localFile then
            source=entry.path and Tracks.preview(entry.path)
            if not source then return end
        else source=love.audio.newSource("assets/"..entry.id..".ogg","stream") end
    end
    local start=entry and entry.preview or s.track.preview or s.track.duration*0.3
    source:setVolume(s.volume/150)
    start=math.min(start,math.max(0,source:getDuration()-15))
    source:seek(start)
    if source:play() then s.preview,s.previewEnd=source,start+15 end
end

function love.load(args)
    s.legacyTest=args and args[1]=="--legacy"
    -- The self test plays by itself and keeps its own save folder.
    local smoke=args and args[1]=="--smoke" and require("smoke")
    local bench=args and args[1]=="--bench" and require("bench")
    love.filesystem.setIdentity(smoke and "musigame-smoke" or bench and "musigame-bench" or "musigame")
    Profile.load(s)
    Comfort.set(s)
    love.window.setMode(1280,720,{resizable=true,minwidth=640,minheight=360})
    love.window.setTitle("Musigame")
    if s.fullscreen then s.fullscreen=love.window.setFullscreen(true,"desktop") end
    Menu.load()
    FX.load()
    if Tracks.load then
        local entry=Tracks.catalog()[Tracks.index("orbit")]
        s.job=Tracks.load("assets/orbit.ogg",entry.genre,true)
        s.job.demo,s.job.initial,s.state=entry,true,"loading"
    else
        s.track=Tracks.demo()
        Profile.refresh(s)
    end
    if smoke then smoke.start(s,args[2]=="full") end
    if bench then bench.start(s,args) end
end

local function back()
    s.practice,s.home=nil,nil
    Lesson.close(s)
    stopPreview()
    s.job=nil
    if not s.track then s.track=Tracks.demo("cipher");Profile.refresh(s) end
    s.track.source:stop()
    s.state,s.message,s.arena,s.lab="menu",nil,nil,nil
end

local function attempt(action)
    s.message=nil
    local ok,err=pcall(action)
    if not ok then
        back()
        s.message="Could not load. "..tostring(err):gsub("^.-:%d+: ",""):sub(1,105)
    end
end

local function start()
    s.arena=Arena.new(s.track.events,s.level,not s.practice and s.adaptive,s.director)
    s.arena.simple=true
    s.arena.survival=true
    s.arena.custom=not s.track.events.survival
    local source=s.track.source
    source:stop()
    source:setVolume(s.volume/100)
    local from=s.practice and s.practice.from or 0
    if s.practice then
        local a=s.arena
        a.time=from
        s.practice.volleys=s.practice.volleys or {}
        a.volleys=s.practice.volleys
        a.static=s.practice.static
        a.training=s.practice.safe
        while a.queue[a.index] and a.queue[a.index].start<from do a.index=a.index+1 end
        a:update(from)
    end
    source:seek(from)
    s.state,s.countdown="countdown",3
end

local function selectFile(path,entry)
    if not path or path=="" then return end
    stopPreview()
    s.track.source:stop()
    if path:lower():match("%.json$") then
        Tracks.chart(path,s.track)
        s.message="Custom chart loaded"
        Profile.refresh(s)
    else
        s.job=Tracks.load(path,entry and entry.genre)
        s.job.entry,s.job.path=entry,path
        s.state="loading"
    end
end

local function poll()
    local job=s.job
    local result=job.channel:pop()
    if not result then
        if job.thread:getError() then error(job.thread:getError()) end
    elseif type(result)=="number" then job.progress=result
    elseif type(result)=="string" then error(result)
    else
        s.track=Tracks.ready(result)
        s.track.path=job.path
        if job.demo then
            local e=job.demo
            local place=require("music_run.tour").place(e.id)
            s.track.bossStage=place and place.boss
            s.track.id,s.track.name,s.track.tempo=e.id,e.name,e.tempo
            s.track.preview=s.track.preview or e.preview
            if not job.initial then Library.remember(s,e.id) end
        elseif job.entry then
            s.links[job.entry.id]=job.path
            Library.remember(s,job.entry.id)
        end
        if not job.demo and not job.entry and job.path then
            s.links[s.track.name]=job.path
            Profile.save(s)
        end
        s.job,s.state=nil,"menu"
        s.message=nil
        Profile.refresh(s)
        if not job.initial and not s.legacyTest then Run.open(s) end
    end
end
function love.threaderror(_,err)
    back()
    s.message="Analysis error: "..err:sub(1,90)
end

function love.filedropped(file)
    if s.state=="menu" or s.state=="songs" then
        attempt(function() selectFile(file:getFilename()) end)
    end
end

local function finishLesson()
    local automatic=s.lesson.automatic
    s.practice=nil
    Lesson.close(s)
    s.taught,s.tutorialVersion=true,9
    Profile.save(s)
    if automatic then start() else back() end
end

local function cues(a)
    for cue in pairs(a.cues) do
        FX.play(s,cue)
        a.cues[cue]=nil
    end
end

--- Open one of the two lists of songs, or return to it after a run.
local function list(name,played)
    if s.popular~=(name=="songs") or not s.catalog then
        s.popular,s.filter=name=="songs",0
        Library.refresh(s,1)
        local goal=not s.popular and require("music_run.tour").next(s.ranks,function(id)
            return Tracks.catalog()[Tracks.index(id)].audioId
        end)
        for i,e in ipairs(s.catalog) do if e.id==goal or e.localFile and e.audioId==s.track.audioId then s.cursor=i end end
    else
        local cursor,filter=s.cursor,s.filter
        s.filter=filter-1
        Library.refresh(s,1)
        s.cursor=math.max(1,math.min(#s.catalog,s.filter==filter and cursor or 1))
        -- After a run the song that was played is chosen, also one that is new here.
        for i,e in ipairs(played and s.catalog or {}) do if e.audioId==s.track.audioId then s.cursor=i end end
    end
    s.state,s.home,s.message=name,name,nil
end

-- What a key says about itself: up the scale for forward, down for back.
local tones={back=0.8,move=1.12,listen=1.12,mode=1.2,modeback=1.05,setmode=1.2}
local steps={volume=true,sfx=true,rhythmVolume=true}
local cast

local function action(name,value)
    if not name then return end
    FX.play(s,"menu",tones[name],(name=="move" or name=="listen") and 0.45 or 0.8)
    if name=="move" then return end
    if name=="listen" then attempt(function() preview(s.catalog[s.cursor]) end);return end
    if s.preview and not ({difficulty=true,mode=true,modeback=true,setmode=true,favorite=true})[name] then
        stopPreview()
        if name=="preview" then return end
    end
    if name=="guide" then attempt(function() require("music_run.guide").open(s) end)
    elseif name=="run" then FX.motor(s);attempt(function() Run.open(s) end)
    elseif name=="preview" then
        attempt(function() preview(s.state~="menu" and s.catalog[s.cursor] or nil) end)
    elseif name=="challenge" then
        local from=math.max(0,math.min(s.track.preview or 0,s.track.duration-30))
        s.practice={from=from,length=30,safe=true,static=false}
        attempt(start)
    elseif name=="practice" then
        s.practice={from=0,length=15,safe=true,static=false}
        s.state="practice"
    elseif name=="songs" or name=="tour" then list(name)
    elseif name=="filter" then Library.refresh(s,1)
    elseif name=="favorite" then
        local id=s.catalog[s.cursor].id
        s.favorites[id]=not s.favorites[id] or nil
        Profile.save(s)
    elseif name=="credits" then s.state="credits"
    elseif name=="tutorial" or (name=="play" and s.tutorialVersion<9) then
        attempt(function() Lesson.open(s,name=="play") end)
    elseif name=="play" or name=="retry" then
        attempt(start)
    elseif name=="choose" then attempt(function() selectFile(Tracks.choose()) end)
    elseif name=="lab" then s.lab=Lab.new(s.track,s.volume);s.state="lab"
    elseif name=="quit" then love.event.quit()
    elseif name=="demo" or name=="select" then
        attempt(function()
            if name=="select" and s.catalog[s.cursor].localFile then
                local entry=s.catalog[s.cursor]
                selectFile(System.exists(entry.path) and entry.path or Tracks.choose(),entry)
                return
            end
            local entries=Tracks.catalog()
            local index=name=="select" and Tracks.index(s.catalog[s.cursor].id) or Tracks.index(s.track.id)%#entries+1
            local entry=entries[index]
            s.job=Tracks.load("assets/"..entry.id..".ogg",entry.genre,true)
            s.job.demo,s.state=entry,"loading"
        end)
    elseif name=="difficulty" then
        s.level=({Normal="Hard",Hard=(s.badges.Normal or s.badges.Hard) and "Expert" or "Easy",Expert="Easy",Easy="Normal"})[s.level]
        Profile.refresh(s)
        Profile.save(s)
    elseif name=="mode" or name=="modeback" or name=="setmode" then
        local way=name=="mode" and 1 or -1
        for i,mode in ipairs(Score.modes) do
            if name~="setmode" and mode==s.mode then value=Score.modes[(i-1+way)%3+1];break end
        end
        s.mode=value
        Profile.save(s)
    elseif name=="settings" then s.state,s.home="settings",nil
    elseif name=="delay" then attempt(function() Sync.open(s) end)
    elseif name=="adaptive" or name=="effects" or name=="shake" or name=="director" or name=="flashes" or name=="colors" then
        s[name]=not s[name]
        Comfort.set(s)
        Profile.save(s)
    elseif name=="habits" then
        -- Switching it off also forgets everything it learned.
        s.habits=not s.habits
        local Habits=require("music_run.habits")
        if not s.habits then Habits.save(Habits.new()) end
        Profile.save(s)
    elseif steps[name] then
        s[name]=(s[name]+10*(value or 1))%110
        Profile.save(s)
    elseif name=="fullscreen" then
        if love.window.setFullscreen(not s.fullscreen,"desktop") then
            s.fullscreen=not s.fullscreen
            Profile.save(s)
        end
    elseif name=="back" then back()
    elseif name=="pause" then
        s.resumeState=s.state
        if s.state=="music" then s.track.source:pause() end
        s.state="paused"
    elseif name=="resume" then
        attempt(function()
            if s.resumeState=="music" then assert(s.track.source:play(),"Audio playback unavailable") end
            s.state=s.resumeState
        end)
    end
end

function love.keypressed(key,_,repeated)
    if key=="f11" or (key=="return" and love.keyboard.isDown("lctrl","rctrl")) then
        if not repeated then action("fullscreen") end
        return
    end
    if s.state=="loading" then
        if key=="escape" and s.track then back() end
        return
    end
    if s.state=='run' then
        if not repeated or key=='left' or key=='right' then Run.key(s,key) end
        return
    end
    if repeated and s.state~="lab" then return end
    if key=="f2" or (key=="2" and s.state~="lab") then s.inspect=not s.inspect;return end
    if key=="f1" or (key=="1" and s.state~="lab") then
        if s.state=="lab" then s.lab:key("v") else s.debug=not s.debug end
        return
    end
    -- The old arena game is only opened by its tests.
    local old=s.legacyTest and s.state=="menu" and ({v="play",l="difficulty"})[key]
    if old then action(old)
    elseif screens[s.state] then action(screens[s.state].key(s,key))
    elseif s.state=="practice" then
        local p=s.practice
        if key=="escape" then back()
        elseif key=="return" then attempt(start)
        elseif key=="s" then p.static=not p.static
        elseif key=="i" then p.safe=not p.safe
        elseif key=="l" then p.length=45-p.length
        elseif key=="left" or key=="right" then p.from=p.from+(key=="left" and -5 or 5) end
        p.from=math.max(0,math.min(p.from,s.track.duration-p.length))
    elseif s.state=="tutorial" then
        if key=="escape" then attempt(finishLesson)
        elseif key=="return" then
            attempt(function() if Lesson.next(s) then finishLesson() end end)
        elseif key=="space" then FX.play(s,s.arena:dash(s.track.source:tell("seconds")))
        end
    elseif s.state=="music" or s.state=="countdown" then
        if key=="j" and s.practice then
            s.practice.static=not s.practice.static
            attempt(start)
        elseif key=="escape" then action("pause")
        elseif key=="space" and s.state=="music" then
            FX.play(s,s.arena:dash(s.track.source:tell("seconds")))
        end
    elseif s.state=="sync" then
        if Sync.key(s,key) then Profile.save(s) end
    elseif s.state=="paused" then
        action(({escape="resume",["return"]="resume",m="back",r="retry"})[key])
    elseif key=="escape" then action("back")
    elseif s.state=="lab" then s.lab:key(key)
    elseif (s.state=="won" or s.state=="lost") and (key=="return" or key=="r") then action("retry") end
end

function love.focus(focused)
    if not focused and s.state=='run' then Run.pause(s) end
    if not focused and (s.state=="music" or s.state=="countdown") then action("pause") end
end

function love.wheelmoved(_,dy)
    if s.state=="songs" and dy~=0 then love.keypressed(dy>0 and "up" or "down") end
end

function love.mousepressed(x,y,button)
    if button~=1 then return end
    if screens[s.state] then action(screens[s.state].click(s,Screen.point(x,y)))
    elseif s.state=="paused" or s.state=="won" or s.state=="lost" then
        action(Menu.hit(s,Screen.point(x,y)))
    end
end

--- Songs that were analysed before the menu could show machines get theirs in the background.
local function castNext()
    local campaign=require("music_run.campaign")
    if not cast then
        local e=s.state=="songs" and s.catalog[s.cursor]
        if e and e.localFile then cast=campaign.cast(e) end
    else
        local card=cast.channel:pop()
        if card==nil and cast.thread:isRunning() then return end
        if type(card)=="string" then campaign.keep(s,cast.entry,card);Profile.save(s) end
        cast=nil
    end
end

function love.update(dt)
    Pad.update(s,dt)
    -- Every change of the picture starts dark and opens up.
    local picture=s.state=="run" and (s.run.arena and not s.run.practice and "arena" or s.run.practice and "practice" or "making") or s.state
    if s.last~=picture then
        if (s.last=="arena" or s.last=="making" or s.last=="practice") and s.home==s.state then list(s.state,true) end
        s.last,s.fade=picture,0.22
    end
    s.fade=math.max(0,s.fade-dt)
    if s.state=='run' then Run.update(s,dt);return end
    if screens[s.state] then castNext() end
    if s.preview and (not s.preview:isPlaying() or s.preview:tell("seconds")>=s.previewEnd) then stopPreview() end
    if FX.motor then FX.motor(s) end
    if s.state=="tutorial" then
        attempt(function()
            if Lesson.update(s) then finishLesson() else cues(s.arena) end
        end)
        return
    end
    if s.state=="loading" then attempt(poll);return end
    if s.state=="lab" then s.lab:update(dt); return end
    if s.state=="dying" then
        s.death=s.death+dt
        if s.death>=0.48 then s.state="lost" end
        return
    end
    local source=s.track.source
    if s.state=="countdown" then
        s.countdown=s.countdown-dt
        if s.countdown<=0 then
            attempt(function()
                assert(source:play(),"Audio playback unavailable")
                s.state="music"
            end)
        end
        return
    end
    if s.state~="music" then return end
    local a=s.arena
    local ended=not source:isPlaying()
    if ended and a.time+dt+0.15<s.track.duration then
        back()
        s.message="Playback interrupted. Select Play to try again."
        return
    end
    local hits,grazes,combo=#a.hits,a.grazes,a.combo
    a:update(ended and s.track.duration or source:tell("seconds"))
    cues(a)
    if #a.hits>hits then FX.play(s,"hit")
    elseif a.grazes>grazes then FX.play(s,math.floor(a.combo)>math.floor(combo) and "combo" or "graze") end
    if s.practice and (ended or a.player.life<=0 or a.time>=s.practice.from+s.practice.length) then
        attempt(start);s.countdown=0;return
    end
    if ended or a.player.life<=0 then
        source:stop()
        local won=a.player.life>0
        s.state=won and "won" or (s.effects and "dying" or "lost")
        s.death=0
        a:finish(won,s.track.duration)
        Profile.finish(s,won)
        FX.play(s,won and "won" or "lost")
    end
end

local function render()
    if s.state=='run' then require('music_run.view')(s);return end
    if s.state=="sync" then Sync.draw(s)
    elseif screens[s.state] then screens[s.state].draw(s)
    elseif s.state=="practice" then Menu.practice(s)
    elseif s.state=="credits" then Menu.credits()
    elseif s.state=="tutorial" then View.draw(s);Lesson.draw(s)
    elseif s.state=="loading" then Making.reading(s)
    elseif s.state=="lab" then s.lab:draw()
    else
        View.draw(s)
        if s.state=="countdown" then Menu.label(74,tostring(math.ceil(s.countdown)),0,235,nil,1280)
        elseif s.state=="paused" or s.state=="won" or s.state=="lost" then Menu.overlay(s) end
    end
end
local function picture()
    render()
    if (s.fade or 0)>0 then
        love.graphics.setColor(0,0,0,s.fade/0.22)
        local x1,y1,x2,y2=Screen.bounds()
        love.graphics.rectangle("fill",x1,y1,x2-x1,y2-y1)
    end
end
function love.draw()
    require("music_run.pacing").frame(s.state=="run" and s.run.mode=="play")
    Screen.draw(picture,s.colors,s.state=="run")
end

function love.gamepadpressed(pad,button)
    Pad.pressed(s,pad,button)
end
