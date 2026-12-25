local Tracks=require("audio.tracks")
local FX=require("audio.fx")
local Menu=require("front.menu")
local Screen=require("front.screen")
local View=require("front.arena_view")
local Lab=require("front.lab")
local Arena=require("arena")
local Lesson=require("tutorial")
local Profile=require("profile")
local s={state="menu"}
local function stopPreview()
    if s.preview then s.preview:stop() end
    s.preview=nil
end

local function preview(entry)
    stopPreview()
    local source=entry and love.audio.newSource("assets/"..entry.id..".ogg","stream") or s.track.source
    local start=entry and entry.preview or s.track.preview or s.track.duration*0.3
    source:setVolume(s.volume/150)
    source:seek(start)
    if source:play() then s.preview,s.previewEnd=source,start+15 end
end

function love.load()
    love.filesystem.setIdentity("musigame")
    Profile.load(s)
    love.window.setMode(1280,720,{resizable=true,minwidth=640,minheight=360})
    love.window.setTitle("Musigame")
    if s.fullscreen then s.fullscreen=love.window.setFullscreen(true,"desktop") end
    Menu.load()
    FX.load()
    s.track=Tracks.demo()
    Profile.refresh(s)
end

local function back()
    Lesson.close(s)
    stopPreview()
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
    s.arena=Arena.new(s.track.events,s.level,s.adaptive,s.director)
    local source=s.track.source
    source:stop()
    source:setVolume(s.volume/100)
    source:seek(0)
    s.state,s.countdown="countdown",3
end

local function selectFile(path)
    if not path or path=="" then return end
    stopPreview()
    s.track.source:stop()
    if path:lower():match("%.json$") then
        Tracks.chart(path,s.track)
        s.message="Custom chart loaded"
        Profile.refresh(s)
    else
        s.job=Tracks.load(path)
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
        s.job,s.state=nil,"menu"
        s.message="Audio analyzed. Drop a JSON chart to override."
        Profile.refresh(s)
    end
end
function love.threaderror(_,err)
    back()
    s.message="Analysis error: "..err:sub(1,90)
end

function love.filedropped(file)
    if s.state=="menu" then attempt(function() selectFile(file:getFilename()) end) end
end

local function finishLesson()
    local automatic=s.lesson.automatic
    Lesson.close(s)
    s.taught,s.tutorialVersion=true,6
    Profile.save(s)
    if automatic then start() else back() end
end

local function cues(a)
    for cue in pairs(a.cues) do
        FX.play(s,cue)
        a.cues[cue]=nil
    end
end

local function action(name)
    if not name then return end
    FX.play(s,"menu")
    if s.preview and name~="difficulty" then
        stopPreview()
        if name=="preview" then return end
    end
    if name=="preview" then
        attempt(function() preview(s.state=="library" and s.catalog[s.cursor] or nil) end)
    elseif name=="library" then
        s.catalog=Tracks.catalog()
        s.cursor=math.max(1,Tracks.index(s.track.id))
        s.state="library"
        attempt(function() preview(s.catalog[s.cursor]) end)
    elseif name=="credits" then s.state="credits"
    elseif name=="tutorial" or (name=="play" and s.tutorialVersion<6) then
        attempt(function() Lesson.open(s,name=="play") end)
    elseif name=="play" or name=="retry" then
        attempt(start)
    elseif name=="choose" then attempt(function() selectFile(Tracks.choose()) end)
    elseif name=="lab" then s.lab=Lab.new(s.track,s.volume);s.state="lab"
    elseif name=="quit" then love.event.quit()
    elseif name=="demo" or name=="select" then
        attempt(function()
            local entries=Tracks.catalog()
            local index=name=="select" and s.cursor or Tracks.index(s.track.id)%#entries+1
            s.track=Tracks.demo(entries[index].id)
            s.state="menu"
            Profile.refresh(s)
        end)
    elseif name=="difficulty" then
        s.level=({Normal="Hard",Hard="Easy",Easy="Normal"})[s.level]
        Profile.refresh(s)
        Profile.save(s)
    elseif name=="settings" then s.state="settings"
    elseif name=="adaptive" or name=="effects" or name=="shake" or name=="director" then
        s[name]=not s[name]
        Profile.save(s)
    elseif name=="volume" or name=="sfx" or name=="rhythmVolume" then
        s[name]=(s[name]+10)%110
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
    if repeated and s.state~="lab" then return end
    if key=="f11" then action("fullscreen");return end
    if key=="f1" then
        if s.state=="lab" then s.lab:key("v") else s.debug=not s.debug end
        return
    end
    if s.state=="menu" then
        action(({["return"]="play",p="lab",b="library",t="tutorial",c="credits",m="preview",q="quit",o="choose",d="demo",s="settings",l="difficulty"})[key])
    elseif s.state=="library" then
        local move=({left=-1,right=1,up=-2,down=2})[key]
        if move then
            s.cursor=(s.cursor-1+move)%#s.catalog+1
            attempt(function() preview(s.catalog[s.cursor]) end)
        else action(({escape="back",["return"]="select",m="preview"})[key]) end
    elseif s.state=="tutorial" then
        if key=="escape" then attempt(finishLesson)
        elseif key=="return" then
            attempt(function() if Lesson.next(s) then finishLesson() end end)
        elseif key=="space" then FX.play(s,s.arena:dash(s.track.source:tell("seconds")))
        elseif key=="e" and s.arena:overdrive() then FX.play(s,"drive") end
    elseif s.state=="music" or s.state=="countdown" then
        if key=="escape" then action("pause")
        elseif key=="e" and s.state=="music" and s.arena:overdrive() then FX.play(s,"drive")
        elseif key=="space" and s.state=="music" then
            FX.play(s,s.arena:dash(s.track.source:tell("seconds")))
        end
    elseif s.state=="paused" then
        action(({escape="resume",["return"]="resume",m="back",r="retry"})[key])
    elseif key=="escape" then back()
    elseif s.state=="lab" then s.lab:key(key)
    elseif s.state=="settings" then
        action(({a="adaptive",v="volume",e="effects",s="shake",d="director",x="sfx",h="rhythmVolume"})[key])
    elseif (s.state=="won" or s.state=="lost") and (key=="return" or key=="r") then action("retry") end
end

function love.focus(focused)
    if not focused and (s.state=="music" or s.state=="countdown") then action("pause") end
end

function love.mousepressed(x,y,button)
    if button~=1 then return end
    if s.state=="library" then
        local index=Menu.cardAt(Screen.point(x,y))
        if index==s.cursor then action("select")
        elseif index then
            s.cursor=index
            attempt(function() preview(s.catalog[index]) end)
        end

    elseif s.state=="menu" or s.state=="settings" or s.state=="paused" or s.state=="won" or s.state=="lost" then
        action(Menu.hit(s,Screen.point(x,y)))
    end
end

function love.update(dt)
    if s.last~=s.state then s.last,s.fade=s.state,0.16 end
    s.fade=math.max(0,s.fade-dt)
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
    if s.state=="menu" or s.state=="settings" then Menu.draw(s)
    elseif s.state=="library" then Menu.library(s)
    elseif s.state=="credits" then Menu.credits()
    elseif s.state=="tutorial" then View.draw(s);Lesson.draw(s)
    elseif s.state=="loading" then Menu.prompt(s)
    elseif s.state=="lab" then s.lab:draw()
    else
        View.draw(s)
        if s.state=="countdown" then Menu.label(74,tostring(math.ceil(s.countdown)),0,235,nil,1280)
        elseif s.state=="paused" or s.state=="won" or s.state=="lost" then Menu.overlay(s) end
    end
    if s.effects and (s.state=="menu" or s.state=="settings") and (s.fade or 0)>0 then
        love.graphics.setColor(0,0,0,s.fade*3)
        love.graphics.rectangle("fill",0,0,1280,720)
    end
end
function love.draw() Screen.draw(render) end
