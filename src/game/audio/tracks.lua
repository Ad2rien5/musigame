local Events = require("audio.events")
local analyze = require("audio.analyze")
local Tracks = {}

function Tracks.demo()
    local source = love.audio.newSource("assets/demo.ogg","static")
    return {name="Neon Transit",source=source,
        events=Events.new(assert(love.filesystem.read("assets/demo.json")),source:getDuration())}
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
    return {name=name,source=love.audio.newSource(sound,"static"),events=events}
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
