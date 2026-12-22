local Player = require("entities.player_file").Player
local Manager = require("entities.enemy_manager").EnemyManager
local GameOver = require("front.game_over")
local HealthBar = require("front.health_bar")
local Menu = require("front.menu")
local Tracks = require("audio.tracks")
local Events = require("audio.events")

local state, track, message = "menu"
local player, manager, invu, spawn, despawn, position, pulse
local keys = {["1"]="straight",["2"]="seek",["3"]="flee",["4"]="arrive"}

function love.load()
    love.window.setMode(1280,720)
    love.window.setTitle("Musigame")
    Menu.load()
end

local function reset()
    player = Player:new(1280,720)
    manager = Manager:new(1280,720)
    manager.player_size = player.radius
    GameOver.hide()
    invu,spawn,despawn,position,pulse = 4,0,0,0,0
end

local function start()
    track = track or Tracks.demo()
    reset()
    track.events.index = 1
    track.source:stop()
    track.source:seek(0)
    assert(track.source:play(),"Audio playback unavailable")
    state = "music"
end

local function attempt(action)
    message = nil
    local ok,err = pcall(action)
    if not ok then
        state = "menu"
        message = "Could not load. "..tostring(err):gsub("^.-:%d+: ",""):sub(1,105)
    end
end

local function selectFile(path)
    if not path or path=="" then return end
    if path:lower():match("%.json$") then
        track = track or Tracks.demo()
        Tracks.chart(path,track)
        message = "Custom chart loaded"
    else
        track = Tracks.open(path)
        message = "Audio analyzed. Drop a JSON chart to override."
    end
end

function love.filedropped(file)
    if state=="menu" then attempt(function() selectFile(file:getFilename()) end) end
end

local function action(name)
    if name=="play" then attempt(start)
    elseif name=="choose" then attempt(function() selectFile(Tracks.choose()) end)
    elseif name=="practice" then
        reset()
        manager:add()
        state = "practice"
    elseif name=="quit" then love.event.quit()
    elseif name=="demo" then track,message = nil,nil end
end

function love.keypressed(key)
    if key=="escape" then
        if track then track.source:stop() end
        state,message = "menu",nil
        GameOver.hide()
    elseif state=="menu" then
        action(({["return"]="play",p="practice",q="quit",o="choose",d="demo"})[key])
    elseif state=="practice" and not GameOver.active and keys[key] then
        manager.movement = keys[key]
    elseif (state=="won" or state=="lost") and key=="return" then
        attempt(start)
    end
end

function love.mousepressed(x,y,button)
    if state=="menu" and button==1 then action(Menu.hit(x,y))
    elseif state=="practice" then GameOver.mousepressed(x,y,button) end
end

local function wave(event)
    Events.wave(manager,event,player)
    pulse = event.intensity
end

function love.update(dt)
    if GameOver.active or (state~="music" and state~="practice") then return end
    if state=="music" then
        pulse = math.max(0,pulse-dt*1.6)
        position = track.source:tell("seconds")
        if not track.source:isPlaying() then
            position = track.source:getDuration()
            track.events:advance(position,wave)
            state = "won"
            return
        end
        track.events:advance(position,wave)
    else
        spawn,despawn = spawn+dt,despawn+dt
        if spawn>3 then manager:add(); spawn=0 end
        if despawn>5 then manager:del(); despawn=0 end
    end
    invu = invu+dt
    player:update(dt)
    if manager:update_pos(dt,player.x,player.y) and invu>=3 then
        invu = 0
        local damage = state=="music" and 20 or manager.size
        if player:hit(damage) then
            if state=="music" then
                track.source:stop()
                state = "lost"
            else GameOver.show() end
        end
    end
end

function love.draw()
    if state=="menu" then Menu.draw(track,message); return end
    local g = love.graphics
    g.clear(0.035+pulse*0.08,0.043,0.095+pulse*0.13)
    manager:draw()
    if invu<3 then g.setColor(0.3,0.6,1) else g.setColor(1,0.25,0.36) end
    g.circle("fill",player.x,player.y,player.radius)
    g.setColor(1,1,1)
    g.circle("line",player.x,player.y,player.radius+2)
    HealthBar.draw(player.life,player.max_life)
    local hint = "1 Straight  2 Seek  3 Flee  4 Arrive"
    if state~="practice" then
        local duration = track.source:getDuration()
        hint = string.format("%.1f / %.1f s",position,duration)
        g.setColor(0.37,0.97,0.79)
        g.rectangle("fill",0,715,1280*position/duration,5)
    end
    g.setColor(1,1,1)
    g.print("Movement: "..manager.movement.." | "..hint,16,64)
    g.print("ESC   /   Menu",1150,18)
    if state=="lost" or state=="won" then Menu.result(state=="won")
    elseif GameOver.active then GameOver.draw() end
end
