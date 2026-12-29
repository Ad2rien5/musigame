local Events = require("audio.events")
local analyze = require("audio.analyze")
local System = require("system")
local Tracks = {}

local json=require("vendor.json")
local catalog
function Tracks.catalog()
    catalog=catalog or json.decode(assert(love.filesystem.read("assets/catalog.json")))
    return catalog
end

function Tracks.index(id)
    for i,entry in ipairs(Tracks.catalog()) do
        if entry.id==id then return i end
    end
    return 0
end

local function digest(bytes)
    return love.data.encode("string","hex",love.data.hash("sha256",bytes))
end

local function read(path)
    local bytes = assert(System.read(path,64*1024*1024+1),"File not found")
    assert(#bytes <= 64*1024*1024,"File exceeds 64 MB")
    return bytes
end

function Tracks.preview(path)
    if not System.exists(path) then return end
    return love.audio.newSource(love.filesystem.newFileData(read(path),path:match("[^/\\]+$")),"stream")
end

-- The light ear only listens to songs that have no full analysis yet.
local function listen(sound,id,progress)
    if love.filesystem.getInfo("mr-"..id.."-htdemucs-1.json") then return end
    local cache="ear-v1-"..id..".json"
    local ok,ear=pcall(json.decode,love.filesystem.read(cache) or "")
    if ok and type(ear)=="table" and type(ear.vocals)=="table" then return ear end
    ear=require("audio.melody")(sound,progress)
    love.filesystem.write(cache,json.encode(ear))
    return ear
end

function Tracks.decode(path,progress,genre,demo)
    local name = path:match("[^/\\]+$")
    local ext = name:lower():match("%.(%w+)$")
    assert(ext=="wav" or ext=="mp3" or ext=="ogg","Choose MP3, WAV or OGG")
    local bytes=demo and assert(love.filesystem.read(path)) or read(path)
    local data = love.filesystem.newFileData(bytes,name)
    local decoder = love.sound.newDecoder(data)
    local duration = decoder:getDuration()
    assert(duration > 0 and duration <= 600,"Choose a track up to 10 minutes")
    assert(duration*decoder:getSampleRate()*decoder:getChannelCount() <= 60000000,
        "Choose a shorter track")
    local sound = love.sound.newSoundData(decoder)
    local id=digest(bytes)
    local ear=not demo and listen(sound,id,progress and function(x) progress(0.1*x) end) or nil
    local cache="chart-v9-"..id.."-"..(genre or "Auto")..".json"
    local saved=love.filesystem.read(cache)
    if saved and pcall(Events.new,saved,sound:getDuration()) then
        local levels,bands,rests=analyze(sound,progress,true,genre)
        return {name=name,sound=sound,genre=genre,chart=saved,audioId=id,levels=levels,bands=bands,rests=rests,ear=ear}
    end
    local events,bpm,beats,levels,bands,tempos,sections,rests=analyze(sound,progress,false,genre)
    if progress then progress(0.9) end
    local chart=json.encode({events=events,boss=sound:getDuration()>=60,bpm=bpm,beats=beats,director=true,tempos=tempos,sections=sections})
    love.filesystem.write(cache,chart)
    return {name=name,genre=genre,sound=sound,chart=chart,audioId=id,levels=levels,bands=bands,rests=rests,ear=ear}
end

function Tracks.ready(result)
    local sound=result.sound
    local track={name=result.name,duration=sound:getDuration(),levels=result.levels,bands=result.bands,rests=result.rests,ear=result.ear,
        -- Generated charts are deterministic for the same audio and analyzer.
        -- JSON object key order may differ between processes.
        audioId=result.audioId,genre=result.genre,chartId="auto-v9-"..(result.genre or "Auto"),
        events=Events.new(result.chart,sound:getDuration()),source=love.audio.newSource(sound,"static")}
    track.events.levels,track.events.bands,track.events.rests=track.levels,track.bands,track.rests
    track.events.genre=result.genre
    track.events.survival=true
    -- Keep the final battle on the last energetic phrase before a long outro.
    if track.events.boss then
        for i=#track.levels,1,-1 do
            if track.levels[i]>.4 then
                track.events.bossEnd=math.min(track.duration,math.max(35,i/25+2))
                break
            end
        end
    end
    track.events.sync=#track.events.beats>=4
    for _,part in ipairs(track.events.sections or {}) do
        if part.kind=="drop" and part.time>10 then track.preview=part.time-8;break end
    end
    return track
end

function Tracks.demo(id)
    id=id or "king"
    local entry=Tracks.catalog()[Tracks.index(id)]
    local track=Tracks.ready(Tracks.decode("assets/"..id..".ogg",nil,entry.genre,true))
    track.name,track.id,track.preview,track.tempo=entry.name,id,entry.preview,entry.tempo
    return track
end

function Tracks.load(path,genre,demo)
    local channel=love.thread.newChannel()
    local thread=love.thread.newThread("audio/worker.lua")
    thread:start(path,channel,genre,demo)
    return {thread=thread,channel=channel,progress=0}
end

function Tracks.chart(path,track)
    local bytes=read(path)
    track.events=Events.new(bytes,track.duration)
    track.events.director=false
    track.events.levels,track.events.bands,track.events.rests=track.levels,track.bands,track.rests
    track.tempo=nil
    track.chartId=digest(bytes)
end

-- Only fixed commands are executed. Selected paths are read as data.
function Tracks.choose()
    local commands = {
        ["OS X"] = [[osascript -e 'POSIX path of (choose file with prompt "Choose a song")']],
        Windows = [[powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $d=New-Object System.Windows.Forms.OpenFileDialog; $d.Filter='Audio|*.mp3;*.wav;*.ogg'; if($d.ShowDialog() -eq 'OK'){[Console]::OutputEncoding=[Text.Encoding]::UTF8; Write-Output $d.FileName}"]],
        Linux = "zenity --file-selection"
    }
    local cmd = commands[love.system.getOS()]
    if not cmd then return end
    local pipe = assert(io.popen(cmd))
    local path = pipe:read("*l")
    pipe:close()
    if path then return path:gsub("\r$","") end
end

return Tracks
