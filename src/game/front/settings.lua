local Menu = require("front.menu")
local Face = require("front.face")
-- Everything that can be changed, in three groups. Left and right change a value.
local g = love.graphics
local label = Menu.label
local S = {}
local function flag(key)
    return function(s)
        return s[key] and "On" or "Off"
    end
end
local function percent(key)
    return function(s)
        return s[key] .. "%"
    end
end
S.groups = {
    {
        "Sound",
        { "volume", "Music", percent("volume") },
        { "sfx", "Sound effects", percent("sfx") },
        { "rhythmVolume", "Rhythm sounds", percent("rhythmVolume") },
        {
            "delay",
            "Sound delay",
            function(s)
                return s.delay .. " ms"
            end,
            "For Bluetooth headphones, which play the sound late",
        },
    },
    {
        "Picture",
        { "fullscreen", "Fullscreen", flag("fullscreen"), "Ctrl + Enter does the same everywhere" },
        { "effects", "Visual effects", flag("effects"), "Glow, trails and the moving stage" },
        { "shake", "Screen shake", flag("shake") },
        {
            "flashes",
            "Flashes",
            function(s)
                return s.flashes and "Full" or "Soft"
            end,
            "Soft takes the bright flashes out of the picture",
        },
        {
            "colors",
            "Color-blind colors",
            flag("colors"),
            "For eyes that see red and green alike: red hurts, yellow warns and blue helps",
        },
    },
    {
        "Game",
        {
            "adaptive",
            "Fits itself to you",
            flag("adaptive"),
            "Songs get a little easier or harder with your runs",
        },
        { "director", "AI Director", flag("director"), "It watches you, answers and guesses where you flee" },
        { "habits", "AI remembers you", flag("habits"), "Switching it off also forgets everything" },
        { "lab", "AI Lab", nil, "The steering behaviours behind the course" },
        { "credits", "Credits", nil },
    },
}
S.rows = {}
for i, group in ipairs(S.groups) do
    for k = 2, #group do
        S.rows[#S.rows + 1] = { item = group[k], group = i, x = 60 + 394 * (i - 1), y = 196 + 66 * (k - 2) }
    end
end

function S.draw(s)
    Face.clear()
    label(52, "Settings", 60, 48)
    for i, group in ipairs(S.groups) do
        label(19, group[1], 78 + 394 * (i - 1), 156, Face.mint)
    end
    for i, row in ipairs(S.rows) do
        local on = i == s.choice
        Face.card(row.x, row.y, 372, 54, on)
        label(19, row.item[2], row.x + 18, row.y + 15)
        label(
            19,
            row.item[3] and row.item[3](s) or "Open",
            row.x,
            row.y + 15,
            on and Face.mint or Face.dim,
            354,
            "right"
        )
    end
    local item = S.rows[s.choice].item
    label(16, s.message or item[4] or "", 0, 560, Face.gold, 1280)
    if item[1] == "colors" or item[1] == "flashes" then
        -- The colors of the game as they look right now.
        for i, c in ipairs({ { Face.pink, "Hurts" }, { Face.gold, "Warns" }, { Face.mint, "Helps" } }) do
            g.setColor(c[1])
            g.circle("fill", 480 + 130 * (i - 1), 618, 11)
            label(16, c[2], 500 + 130 * (i - 1), 610)
        end
    end
    label(
        16,
        "Arrows   Choose and change          Enter   Change          Esc   Back",
        0,
        668,
        Face.mint,
        1280
    )
end

function S.at(x, y)
    for i, row in ipairs(S.rows) do
        if x >= row.x and x <= row.x + 372 and y >= row.y and y <= row.y + 54 then
            return i
        end
    end
end

--- What a click means. The left half of a value makes it smaller.
function S.click(s, x, y)
    local i = S.at(x, y)
    if i then
        s.choice = i
        return S.rows[i].item[1], x < S.rows[i].x + 186 and -1 or 1
    elseif y > 650 then
        return "back"
    end
end

function S.key(s, key)
    local row = S.rows[s.choice]
    if key == "escape" then
        return "back"
    elseif key == "return" then
        return row.item[1], 1
    elseif key == "left" or key == "right" then
        if row.item[3] then
            return row.item[1], key == "left" and -1 or 1
        end
        return "move"
    elseif key == "up" or key == "down" then
        s.choice = (s.choice - 1 + (key == "up" and -1 or 1)) % #S.rows + 1
        return "move"
    elseif key == "tab" then
        -- On to the next group.
        for i, x in ipairs(S.rows) do
            if x.group == row.group % #S.groups + 1 then
                s.choice = i
                break
            end
        end
        return "move"
    end
end

return S
