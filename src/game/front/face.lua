local Menu = require("front.menu")
local balance = require("music_run.balance")
local Score = require("music_run.score")
-- The parts several screens share: the machine of a song, its stars and the modes.
local g = love.graphics
local F = { gold = { 1, 0.76, 0.26 }, mint = { 0.33, 0.96, 0.85 }, dim = { 0.64, 0.68, 0.82 } }
F.violet, F.panel, F.bg = { 0.66, 0.55, 0.98 }, { 0.085, 0.09, 0.175 }, { 0.043, 0.043, 0.102 }
F.pink = { 1, 0.29, 0.49 }

function F.clear()
    g.setColor(F.bg)
    g.rectangle("fill", 0, 0, 1280, 720)
end

function F.card(x, y, w, h, on)
    g.setColor(on and { 0.08, 0.19, 0.23 } or F.panel)
    g.rectangle("fill", x, y, w, h, 10)
    if on then
        g.setColor(F.mint)
        g.setLineWidth(2)
        g.rectangle("line", x, y, w, h, 10)
        g.setLineWidth(1)
    end
end

--- The machine of a song, looking out of the screen. `beat` lets it play. A song nobody
-- has opened yet has none, so only a question mark waits there.
function F.machine(card, x, y, scale, time, beat, light)
    local face = card and card.face
    light = light or 1
    if not face or type(face.contour) ~= "table" or #face.contour < 16 then
        g.setColor(0.4, 0.42, 0.6, light)
        g.setLineWidth(2)
        g.circle("line", x, y, 50 * scale)
        if scale > 0.8 then
            Menu.label(52, "?", x - 60, y - 30, { 0.4, 0.42, 0.6, light }, 120)
        end
        return
    end
    local function tone(c)
        return { c[1] * light, c[2] * light, c[3] * light }
    end
    require("music_run.machine_frame").draw({
        x = x,
        y = y,
        angle = math.pi / 2,
        lean = 0.1 * math.sin(0.9 * time),
        blow = 0,
        mark = face,
        color = tone(face.line),
        other = tone(face.beam),
        size = 1,
        scale = scale,
        open = 0.6 + 0.3 * math.sin(0.7 * time),
        ring = beat,
        step = math.floor(time),
        pulse = beat,
        bass = 0.35 + 0.5 * beat,
        voice = 0.5 + 0.3 * math.sin(1.3 * time),
        turn = 0.25 * time,
        time = time,
    })
end

--- One to five dots, filled up to the difficulty.
function F.level(x, y, n)
    for i = 1, 5 do
        g.setColor(i <= n and F.violet or { 0.22, 0.23, 0.38 })
        g.circle("fill", x + 14 * (i - 1), y, 4)
    end
end

--- The three modes of a song side by side with their stars. The chosen one shines.
function F.stars(s, digest, x, y, w)
    for i, mode in ipairs(Score.modes) do
        local left, on = x + (i - 1) * (w + 12), s.mode == mode
        F.card(left, y, w, 62, on)
        Menu.label(16, balance.modes[mode].name, left, y + 9, not on and F.dim or nil, w)
        local kept = digest and Score.earned(s.ranks, mode, digest) or {}
        for k, goal in ipairs(Score.goals) do
            Menu.star(left + w / 2 + 26 * (k - 2), y + 43, 9, kept[goal] and F.gold or nil)
        end
    end
end
--- Which mode was clicked there.
function F.modeAt(mx, my, x, y, w)
    for i, mode in ipairs(Score.modes) do
        local left = x + (i - 1) * (w + 12)
        if mx >= left and mx <= left + w and my >= y and my <= y + 62 then
            return mode
        end
    end
end

--- The digest a song is remembered by.
function F.digest(entry)
    return entry.audioId or entry.card and entry.card.id
end

return F
