local Tracks=require("audio.tracks")
local Menu=require("front.menu")
local View=require("front.arena_view")
local Lab=require("front.lab")
local Arena=require("arena")
local json=require("vendor.json")
local s={state="menu",level="Normal",effects=true,shake=true,adaptive=true,volume=70,records={}}

local function recordKey()
    return s.track.name.."|"..tostring(s.track.duration).."|"..s.level
end

local function refresh()
    s.record=s.records[recordKey()] or 0
end

function love.load()
    love.window.setMode(1280,720)
    love.window.setTitle("Musigame")
    love.filesystem.setIdentity("musigame")
    Menu.load()
    local ok,data=pcall(json.decode,love.filesystem.read("scores.json") or "{}")
    if ok and type(data)=="table" then
        for key,value in pairs(data) do
            if type(key)=="string" and type(value)=="number" then s.records[key]=value end
        end
    end
    s.track=Tracks.demo()
    refresh()
end

local function back()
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
    s.message=nil
    s.arena=Arena.new(s.track.events,s.level,s.adaptive)
    local source=s.track.source
    source:stop()
    source:setVolume(s.volume/100)
    source:seek(0)
    assert(source:play(),"Audio playback unavailable")
    s.state="music"
end

local function selectFile(path)
    if not path or path=="" then return end
    if path:lower():match("%.json$") then
        Tracks.chart(path,s.track)
        s.message="Custom chart loaded"
    else
        s.track=Tracks.open(path)
        s.message="Audio analyzed. Drop a JSON chart to override."
    end
    refresh()
end

function love.filedropped(file)
    if s.state=="menu" then attempt(function() selectFile(file:getFilename()) end) end
end

local function action(name)
    if name=="play" or name=="retry" then attempt(start)
    elseif name=="choose" then attempt(function() selectFile(Tracks.choose()) end)
    elseif name=="lab" then s.lab=Lab.new();s.state="lab"
    elseif name=="quit" then love.event.quit()
    elseif name=="demo" then attempt(function() s.track=Tracks.demo(s.track.id=="orbit");refresh() end)
    elseif name=="difficulty" then
        s.level=({Normal="Hard",Hard="Easy",Easy="Normal"})[s.level]
        refresh()
    elseif name=="settings" then s.state="settings"
    elseif name=="adaptive" or name=="effects" or name=="shake" then s[name]=not s[name]
    elseif name=="volume" then s.volume=(s.volume+10)%110
    elseif name=="back" then back()
    elseif name=="pause" then s.track.source:pause();s.state="paused"
    elseif name=="resume" then
        attempt(function()
            assert(s.track.source:play(),"Audio playback unavailable")
            s.state="music"
        end)
    end
end

function love.keypressed(key,_,repeated)
    if repeated and s.state~="lab" then return end
    if key=="f1" then
        if s.state=="lab" then s.lab:key("v") else s.debug=not s.debug end
        return
    end
    if s.state=="menu" then
        action(({["return"]="play",p="lab",q="quit",o="choose",d="demo",s="settings",l="difficulty"})[key])
    elseif s.state=="music" then
        if key=="escape" then action("pause")
        elseif key=="space" then s.arena.player:dash() end
    elseif s.state=="paused" then
        action(({escape="resume",["return"]="resume",m="back",r="retry"})[key])
    elseif key=="escape" then back()
    elseif s.state=="lab" then s.lab:key(key)
    elseif s.state=="settings" then
        action(({a="adaptive",v="volume",e="effects",s="shake"})[key])
    elseif key=="return" or key=="r" then action("retry") end
end

function love.focus(focused)
    if not focused and s.state=="music" then action("pause") end
end

function love.mousepressed(x,y,button)
    if button==1 and s.state~="music" and s.state~="lab" then action(Menu.hit(s,x,y)) end
end

function love.update(dt)
    if s.state=="lab" then s.lab:update(dt); return end
    if s.state~="music" then return end
    local source=s.track.source
    local ended=not source:isPlaying()
    local a=s.arena
    a:update(ended and s.track.duration or source:tell("seconds"))
    if ended or a.player.life<=0 then
        source:stop()
        local won=a.player.life>0
        s.state=won and "won" or "lost"
        a:finish(won,s.track.duration)
        s.newBest=a.score>s.record
        if s.newBest then
            s.records[recordKey()]=a.score
            refresh()
            if not love.filesystem.write("scores.json",json.encode(s.records)) then
                s.message="Could not save your score."
            end
        end
    end
end

function love.draw()
    if s.state=="menu" or s.state=="settings" then Menu.draw(s)
    elseif s.state=="lab" then s.lab:draw()
    else
        View.draw(s)
        if s.state~="music" then Menu.overlay(s) end
    end
end
