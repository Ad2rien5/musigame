local Menu = require("front.menu")
local Face = require("front.face")
local Score = require("music_run.score")
-- All songs in one list. On the right the machine of the chosen one, its stars and its goal.
local g = love.graphics
local label = Menu.label
local S = { rows = 9 }
local left, top, wide, step = 60, 104, 640, 60
local side = 750

local function first(s)
    return math.max(0, math.min(#s.catalog - S.rows, s.cursor - math.ceil(S.rows / 2)))
end

function S.draw(s)
    Face.clear()
    label(36, "Songs", left, 36)
    label(16, "G   " .. s.filterName, left + 140, 52, Face.violet)
    label(16, s.cursor .. " of " .. #s.catalog, left, 52, Face.dim, wide, "right")
    local offset = first(s)
    for i = offset + 1, math.min(#s.catalog, offset + S.rows) do
        local e, y, on = s.catalog[i], top + (i - offset - 1) * step, i == s.cursor
        Face.card(left, y, wide, step - 8, on)
        label(19, (s.favorites[e.id] and "* " or "") .. Menu.fit(19, e.name, 380), left + 18, y + 7)
        label(14, Menu.fit(14, e.artist .. "   ·   " .. e.genre, 380), left + 18, y + 31, Face.dim)
        local sum = Score.total(s.ranks, Face.digest(e) or "")
        Menu.star(left + 566, y + 26, 9, sum.count > 0 and Face.gold or nil)
        label(16, sum.count .. " / 9", left + 582, y + 19, sum.count > 0 and Face.gold or Face.dim)
        if e.card then
            Face.level(left + 452, y + 26, e.card.difficulty)
        else
            label(14, "New", left + 452, y + 20, Face.mint)
        end
    end
    if #s.catalog > S.rows then
        local all = S.rows * step - 8
        g.setColor(0.2, 0.2, 0.36)
        g.rectangle("fill", left + wide + 10, top, 4, all, 2)
        g.setColor(Face.violet)
        g.rectangle(
            "fill",
            left + wide + 10,
            top + all * offset / #s.catalog,
            4,
            all * S.rows / #s.catalog,
            2
        )
    end
    local e = s.catalog[s.cursor]
    local t = s.effects and love.timer.getTime() or 0
    Face.machine(e.card, side + 235, 196, 1.25, t, s.preview and 0.5 + 0.5 * math.sin(6 * t) or 0)
    label(24, Menu.fit(24, e.name, 460), side, 312, nil, 470)
    label(16, Menu.fit(16, e.artist, 460), side, 344, Face.dim, 470)
    local quick = e.localFile and e.status ~= "FOUR STEMS"
    local note = not e.card and "Its level is written when you open it"
        or Menu.clock(e.card.length) .. (quick and "   ·   quick estimate" or "")
    label(14, note, side, 372, Face.dim, 470)
    local digest = Face.digest(e)
    Face.stars(s, digest, side, 404, 148)
    local best = digest and Score.best(s.ranks, s.mode, digest)
    local text = "Not played on this mode yet"
    if best and best.share >= 1 then
        text = "Best run   " .. best.points
    elseif best then
        text = string.format("Best run   %d%% of the song", math.floor(100 * best.share))
    end
    label(16, text, side, 486, nil, 470)
    local mode, goal = Score.goal(s.ranks, digest or "")
    label(16, (mode and "Next star      " or "") .. goal, side, 516, Face.gold, 470)
    label(14, "Left / Right   Mode        F   Favorite        G   Filter", side, 566, Face.dim, 470)
    label(14, "O   Add a song        M   " .. (s.preview and "Stop" or "Listen"), side, 592, Face.dim, 470)
    if s.message then
        label(14, s.message, side, 622, Face.gold, 470)
    end
    label(16, "Enter   Play          Esc   Back", 0, 668, Face.mint, 1280)
end

function S.click(s, x, y)
    local i = math.floor((y - top) / step) + 1
    if x >= left and x <= left + wide and i >= 1 and i <= S.rows and (y - top) % step < step - 8 then
        i = i + first(s)
        if s.catalog[i] then
            local again = s.cursor == i
            s.cursor = i
            return again and "select" or "listen"
        end
        return
    end
    local mode = Face.modeAt(x, y, side, 404, 148)
    if mode then
        return "setmode", mode
    elseif (x - side - 235) ^ 2 + (y - 196) ^ 2 < 100 ^ 2 then
        return "preview"
    elseif y > 650 then
        return x > 640 and "back" or "select"
    end
end

local keys = {
    ["return"] = "select",
    escape = "back",
    m = "preview",
    o = "choose",
    g = "filter",
    f = "favorite",
    l = "mode",
    right = "mode",
    left = "modeback",
}
function S.key(s, key)
    local move = ({ up = -1, down = 1, pageup = -S.rows, pagedown = S.rows })[key]
    if move then
        local to = s.cursor + move
        -- One step runs around, a page stops at the end.
        s.cursor = math.abs(move) == 1 and (to - 1) % #s.catalog + 1 or math.max(1, math.min(#s.catalog, to))
        return "listen"
    end
    return keys[key]
end

return S
