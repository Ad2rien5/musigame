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

function Tracks.demo(short)
    local id = short and "demo" or "orbit"
    local sound = love.sound.newSoundData("assets/"..id..".ogg")
    local source = love.audio.newSource(sound,"static")
    return {name=short and "Neon Transit" or "Orbit Shift",id=id,source=source,
        levels=envelope(sound),duration=source:getDuration(),
        events=Events.new(assert(love.filesystem.read("assets/"..id..".json")),source:getDuration())}
end

local function read(path)
    local f = assert(io.open(path,"rb"))
    local bytes = f:read(64*1024*1024+1)
    f:close()
    assert(bytes and #bytes <= 64*1024*1024,"File exceeds 64 MB")
    return bytes
end

function Tracks.open(path,chart)
    local name = path:match("[^/\\]+$")
    local ext = name:lower():match("%.(%w+)$")
    assert(ext=="wav" or ext=="mp3" or ext=="ogg","Choose MP3, WAV or OGG")
    local data = love.filesystem.newFileData(read(path),name)
    local decoder = love.sound.newDecoder(data)
    local duration = decoder:getDuration()
    assert(duration > 0 and duration <= 600,"Choose a track up to 10 minutes")
    assert(duration*decoder:getSampleRate()*decoder:getChannelCount() <= 60000000,
        "Choose a shorter track")
    local sound = love.sound.newSoundData(decoder)
    local events = Events.new(chart or analyze(sound),sound:getDuration())
    return {name=name,levels=envelope(sound),duration=sound:getDuration(),
        source=love.audio.newSource(sound,"static"),events=events}
end

function Tracks.chart(path,track)
    track.events = Events.new(read(path),track.source:getDuration())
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
