local Events = require("audio.events")
local analyze = require("audio.analyze")
local Tracks = {}

local function envelope(sound)
    local samples,rate = sound:getSampleCount(),sound:getSampleRate()
    local step = math.floor(rate/25)
    local levels,peak = {},0.001
    for start=0,samples-1,step do
        local sum,n = 0,0
        for i=start,math.min(start+step-1,samples-1),40 do
            sum,n = sum+sound:getSample(i,1)^2,n+1
        end
        levels[#levels+1] = math.sqrt(sum/n)
        peak = math.max(peak,levels[#levels])
    end
    for i,v in ipairs(levels) do levels[i] = v/peak end
    return levels
end

local json=require("vendor.json")
local function digest(bytes)
    return love.data.encode("string","hex",love.data.hash("sha256",bytes))
end

local function build(name,sound,bytes,chart)
    local duration=sound:getDuration()
    return {name=name,levels=envelope(sound),duration=duration,
        source=love.audio.newSource(sound,"static"),events=Events.new(chart,duration),
        audioId=digest(bytes),chartId=digest(chart)}
end

function Tracks.demo(id)
    id=id or "nova"
    local file="assets/"..id
    local bytes=assert(love.filesystem.read(file..".ogg"))
    local sound=love.sound.newSoundData(love.filesystem.newFileData(bytes,id..".ogg"))
    local names={nova="Nova Protocol",orbit="Orbit Shift",demo="Neon Transit"}
    local track=build(names[id],sound,bytes,assert(love.filesystem.read(file..".json")))
    track.id=id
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

function Tracks.decode(path,progress)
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
    local events,bpm,beats=analyze(sound,progress)
    if progress then progress(0.9) end
    local chart=json.encode({events=events,bpm=bpm,beats=beats,director=true})
    return {name=name,sound=sound,chart=chart,audioId=digest(bytes),levels=envelope(sound)}
end

function Tracks.ready(result)
    local sound=result.sound
    local track={name=result.name,duration=sound:getDuration(),levels=result.levels,
        -- Generated charts are deterministic for the same audio and analyzer.
        -- JSON object key order may differ between processes.
        audioId=result.audioId,chartId="auto-v3",
        events=Events.new(result.chart,sound:getDuration()),source=love.audio.newSource(sound,"static")}
    return track
end

function Tracks.load(path)
    local channel=love.thread.newChannel()
    local thread=love.thread.newThread("audio/worker.lua")
    thread:start(path,channel)
    return {thread=thread,channel=channel,progress=0}
end

function Tracks.chart(path,track)
    local bytes=read(path)
    track.events=Events.new(bytes,track.duration)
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
