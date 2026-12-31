local Menu = require("front.menu")
local Face = require("front.face")
local Score = require("music_run.score")
-- The first screen: the chosen song and its machine, and five ways to go on.
local g = love.graphics
local label = Menu.label
local H = {}
H.rows = {
    { "run", "Play" },
    { "songs", "Songs" },
    { "tour", "Tour" },
    { "guide", "Tutorial" },
    { "settings", "Settings" },
}
local hints = { run = "ENTER", songs = "H", tour = "B", guide = "T", settings = "S" }
local left, top, wide, step, tall = 88, 236, 400, 66, 54
local middle = 900

local function digest(s)
    return s.track.audioId
end

function H.draw(s)
    Face.clear()
    local track = s.track
    local levels = track.levels
    local now = s.preview and track.source:isPlaying() and track.source:tell("seconds")
        or love.timer.getTime()
    local t = s.effects and now or 0
    local index = math.floor(t * 25) % #levels
    local power = levels[index + 1]
    local card = require("music_run.campaign").card(s, track)
    local face = card and card.face
    local a, b = face and face.line or { 0.35, 0.8, 1 }, face and face.beam or Face.violet
    -- The song runs around its machine.
    g.setLineWidth(2)
    for i = 0, 179 do
        local u = i * math.pi / 90
        local energy = levels[(i + index) % #levels + 1]
        local mix = 0.5 + 0.5 * math.cos(u)
        local r = 158 + 8 * power
        g.setColor(a[1] + (b[1] - a[1]) * mix, a[2] + (b[2] - a[2]) * mix, a[3] + (b[3] - a[3]) * mix, 0.85)
        local c, d = math.cos(u - math.pi / 2), math.sin(u - math.pi / 2)
        g.line(
            middle + r * c,
            222 + r * d,
            middle + (r + 5 + 44 * energy) * c,
            222 + (r + 5 + 44 * energy) * d
        )
    end
    Face.machine(card, middle, 222, 1.5, t, s.effects and power ^ 2 or 0)

    label(74, "Musigame", left - 4, 78)
    label(16, "Every song is a fight", left, 172, Face.mint)
    local mx, my = require("front.screen").point(love.mouse.getPosition())
    for i, row in ipairs(H.rows) do
        local y = top + (i - 1) * step
        local on, over = i == s.focus, H.at(mx, my) == i
        g.setColor(on and Face.mint or over and { 0.2, 0.2, 0.36 } or Face.panel)
        g.rectangle("fill", left, y, wide, tall, 10)
        label(24, row[2], left + 22, y + 13, on and Face.bg or nil)
        label(14, hints[row[1]], left, y + 20, on and Face.bg or Face.dim, wide - 22, "right")
    end
    label(16, "O   Open a song", left, 588, Face.mint)
    label(16, "Q   Quit", left, 588, Face.dim, wide, "right")
    label(
        14,
        s.message or "Or drop an MP3, WAV or OGG file here",
        left,
        618,
        s.message and Face.gold or Face.dim,
        wide,
        "left"
    )

    label(36, Menu.fit(36, track.name, 560), middle - 300, 436, nil, 600)
    local length = Menu.clock(card and card.length or track.duration)
    label(16, length, middle - 130, 487, Face.dim, 110, "right")
    Face.level(middle + 14, 496, card and card.difficulty or 0)
    Face.stars(s, digest(s), middle - 270, 520, 172)
    local mode, goal = Score.goal(s.ranks, digest(s))
    label(19, (mode and "Next star      " or "") .. goal, middle - 300, 604, Face.gold, 600)
    label(
        14,
        "Left / Right   Mode          D   Next song          M   " .. (s.preview and "Stop" or "Listen"),
        middle - 300,
        642,
        Face.dim,
        600
    )
end

function H.at(x, y)
    for i in ipairs(H.rows) do
        local row = top + (i - 1) * step
        if x >= left and x <= left + wide and y >= row and y <= row + tall then
            return i
        end
    end
end

--- What a click means: an action, and sometimes a mode.
function H.click(s, x, y)
    local i = H.at(x, y)
    if i then
        s.focus = i
        return H.rows[i][1]
    end
    local mode = Face.modeAt(x, y, middle - 270, 520, 172)
    if mode then
        return "setmode", mode
    elseif y >= 580 and y <= 612 and x >= left and x <= left + 200 then
        return "choose"
    elseif y >= 580 and y <= 612 and x >= left + 280 and x <= left + wide then
        return "quit"
    elseif (x - middle) ^ 2 + (y - 222) ^ 2 < 200 ^ 2 then
        return "preview"
    elseif x > middle - 300 and y > 430 and y < 512 or x > middle - 300 and y > 632 and y < 664 then
        return "demo"
    end
end

local keys = {
    n = "run",
    p = "lab",
    b = "tour",
    h = "songs",
    t = "guide",
    c = "credits",
    m = "preview",
    q = "quit",
    o = "choose",
    d = "demo",
    s = "settings",
    l = "mode",
    right = "mode",
    left = "modeback",
}
function H.key(s, key)
    if key == "up" or key == "down" then
        s.focus = (s.focus - 1 + (key == "up" and -1 or 1)) % #H.rows + 1
        return "move"
    elseif key == "return" then
        return H.rows[s.focus][1]
    end
    return keys[key]
end

return H
