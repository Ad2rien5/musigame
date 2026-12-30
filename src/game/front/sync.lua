-- Sound over Bluetooth arrives late, often by a fifth of a second. Here a light blinks
-- with a click, and the player moves the light until both come together. The game then
-- runs that much behind the song.
local label = require("front.menu").label
local g = love.graphics
local Sync = { most = 350, step = 10 }
-- Clicks are far apart, so a late one cannot be taken for the one before.
local period, rate = 0.9, 22050
local source

--- One loop with a click at its start.
local function click()
    local data = love.sound.newSoundData(math.floor(period * rate), rate, 16, 1)
    for i = 0, math.floor(0.12 * rate) do
        local t = i / rate
        local x = math.exp(-45 * t) * math.sin(2 * math.pi * 1100 * t)
            + 0.7 * math.exp(-30 * t) * math.sin(2 * math.pi * 90 * t)
        data:setSample(i, math.max(-1, math.min(1, 0.6 * x)))
    end
    local new = love.audio.newSource(data, "static")
    new:setLooping(true)
    return new
end

function Sync.open(s)
    source = source or click()
    source:setVolume(math.max(0.3, s.volume / 100))
    source:seek(0)
    source:play()
    s.state = "sync"
end

function Sync.close(s)
    if source then
        source:stop()
    end
    if s.state == "sync" then
        s.state = "settings"
    end
end

--- True when the delay has changed.
function Sync.key(s, key)
    local way = ({ left = -1, a = -1, right = 1, d = 1 })[key]
    if way then
        s.delay = math.max(0, math.min(Sync.most, s.delay + way * Sync.step))
        return true
    elseif key == "escape" or key == "return" then
        Sync.close(s)
    end
end

--- How long ago the click was heard, in seconds.
function Sync.age(at, delay)
    return (at - delay / 1000) % period
end

function Sync.draw(s)
    g.setColor(0.043, 0.043, 0.102)
    g.rectangle("fill", 0, 0, 1280, 720)
    local mint, dim = { 0.33, 0.96, 0.85 }, { 0.64, 0.68, 0.82 }
    label(36, "Sound delay", 0, 84, mint, 1280)
    label(
        19,
        "Bluetooth headphones play the sound late. Press Left or Right until light and click come together",
        0,
        144,
        dim,
        1280
    )
    local age = Sync.age(source:tell("seconds"), s.delay)
    local flash = math.max(0, 1 - age / 0.16)
    g.setColor(mint[1], mint[2], mint[3], 0.12 + 0.88 * flash)
    g.circle("fill", 640, 340, 54 + 18 * flash)
    -- The ring closes in on the light, so the moment can be seen coming.
    g.setColor(mint[1], mint[2], mint[3], 0.6)
    g.setLineWidth(3)
    g.circle("line", 640, 340, 72 + 150 * (1 - age / period))
    label(52, s.delay .. " ms", 0, 540, nil, 1280)
    label(
        16,
        "Left  /  Right   Move the light       Enter   Done       Cable and speakers need 0",
        0,
        622,
        dim,
        1280
    )
end

return Sync
