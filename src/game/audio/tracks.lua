local Events = require("audio.events")
local analyze = require("audio.analyze")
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

local function build(name,sound,bytes,chart)
    local duration=sound:getDuration()
    local levels,bands,rests=analyze(sound,nil,true)
    return {name=name,levels=levels,bands=bands,rests=rests,duration=duration,
        source=love.audio.newSource(sound,"static"),events=Events.new(chart,duration),
        audioId=digest(bytes),chartId=digest(chart)}
end

function Tracks.demo(id)
    id=id or "king"
    local file="assets/"..id
    local bytes=assert(love.filesystem.read(file..".ogg"))
    local sound=love.sound.newSoundData(love.filesystem.newFileData(bytes,id..".ogg"))
    local entry=Tracks.catalog()[Tracks.index(id)]
    local track=build(entry.name,sound,bytes,assert(love.filesystem.read(file..".json")))
    track.id,track.preview,track.tempo=id,entry.preview,entry.tempo
    track.events.levels,track.events.bands,track.events.rests=track.levels,track.bands,track.rests
    track.genre,track.events.genre=entry.genre,entry.genre
    track.events.sync=true
    if #track.events.beats>0 and track.events.sections then
        track.events.snapBoss=true
        return track
    end
    local duration=track.duration
    track.events.sections={{time=0,kind="intro"},{time=duration*.18,kind="build"},
        {time=duration*.42,kind="drop"},{time=duration*.64,kind="breakdown"},{time=duration*.78,kind="finale"}}
    track.events.bpm=120
    track.events.beats={}
    for i=0,math.floor(track.duration*2) do track.events.beats[i+1]=i/2 end
    return track
end

local function read(path)
    local f = assert(io.open(path,"rb"))
    local bytes = f:read(64*1024*1024+1)
    f:close()
    assert(bytes and #bytes <= 64*1024*1024,"File exceeds 64 MB")
    return bytes
end

function Tracks.preview(path)
    local file=io.open(path,"rb")
    if not file then return end
    file:close()
    return love.audio.newSource(love.filesystem.newFileData(read(path),path:match("[^/]+$")),"stream")
end

function Tracks.decode(path,progress,genre)
    local name = path:match("[^/\\]+$")
    local ext = name:lower():match("%.(%w+)$")
    assert(ext=="wav" or ext=="mp3" or ext=="ogg","Choose MP3, WAV or OGG")
    local bytes=read(path)
    local data = love.filesystem.newFileData(bytes,name)
    local decoder = love.sound.newDecoder(data)
    local duration = decoder:getDuration()
    assert(duration > 0 and duration <= 600,"Choose a track up to 10 minutes")
    assert(duration*decoder:getSampleRate()*decoder:getChannelCount() <= 60000000,
        "Choose a shorter track")
    local sound = love.sound.newSoundData(decoder)
    local id=digest(bytes)
    local repertoire=require("audio.repertoire")
    local rests={}
    local custom,map=repertoire(id,sound:getDuration(),rests)
    if custom then
        local levels,bands,silences=analyze(sound,progress,true,map.genre)
        for _,r in ipairs(silences) do rests[#rests+1]=r end
        table.sort(rests,function(a,b) return a.time<b.time end)
        return {name=map.name,preview=map.preview,sound=sound,genre=map.genre,chart=json.encode(custom),
            audioId=id,levels=levels,bands=bands,rests=rests}
    end
    local cache="chart-v8-"..id.."-"..(genre or "Auto")..".json"
    local saved=love.filesystem.read(cache)
    if saved and pcall(Events.new,saved,sound:getDuration()) then
        local levels,bands,rests=analyze(sound,progress,true,genre)
        return {name=name,sound=sound,genre=genre,chart=saved,audioId=id,levels=levels,bands=bands,rests=rests}
    end
    local events,bpm,beats,levels,bands,tempos,sections,rests=analyze(sound,progress,false,genre)
    if progress then progress(0.9) end
    local chart=json.encode({events=events,boss=sound:getDuration()>=60,bpm=bpm,beats=beats,director=true,tempos=tempos,sections=sections})
    love.filesystem.write(cache,chart)
    return {name=name,genre=genre,sound=sound,chart=chart,audioId=id,levels=levels,bands=bands,rests=rests}
end

function Tracks.ready(result)
    local sound=result.sound
    local track={name=result.name,duration=sound:getDuration(),levels=result.levels,bands=result.bands,rests=result.rests,
        -- Generated charts are deterministic for the same audio and analyzer.
        -- JSON object key order may differ between processes.
        audioId=result.audioId,genre=result.genre,preview=result.preview,chartId=result.preview and "live-v8" or "auto-v8-"..(result.genre or "Auto"),
        events=Events.new(result.chart,sound:getDuration()),source=love.audio.newSource(sound,"static")}
    track.events.levels,track.events.bands,track.events.rests=track.levels,track.bands,track.rests
    track.events.genre=result.genre
    track.events.authored=result.preview~=nil
    track.events.sync=not track.events.authored and #track.events.beats>=4 and (#track.events.tempos>1 or track.events.bpm~=nil)
    return track
end

function Tracks.load(path,genre)
    local channel=love.thread.newChannel()
    local thread=love.thread.newThread("audio/worker.lua")
    thread:start(path,channel,genre)
    return {thread=thread,channel=channel,progress=0}
end

function Tracks.chart(path,track)
    local bytes=read(path)
    track.events=Events.new(bytes,track.duration)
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
