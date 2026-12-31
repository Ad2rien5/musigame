local json = require("vendor.json")
local Signature = require("music_run.signature")
local Chamber = require("music_run.chamber")
-- The language in which the AI writes attacks. A theme says where the shots come
-- from, the shape of their front, where its ways through are and what changes when
-- it returns. Shots stay straight rays on the shared clock like all others.
local T = {}
local pi, sin, cos, tan = math.pi, math.sin, math.cos, math.tan
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

-- The verses, the chorus, and the parts in between.
T.roles = { "main", "chorus", "bridge" }
T.from = { "top", "bottom", "left", "right", "sides", "ends", "center", "corners", "rover" }
T.front = { "flat", "arrow", "melody", "steps" }
T.ways = { "comb", "door", "doors" }
T.grow = { "mirror", "sway", "echo" }
-- What a wave does on its way: it flies on, turns on a beat, comes back, stands still
-- for a moment, winds, or curls.
T.flight = { "straight", "turn", "return", "hover", "snake", "swirl" }
T.strikes = { "equalizer", "strings", "turntable", "drumkit" }

local opposite = {
    top = "bottom",
    bottom = "top",
    left = "right",
    right = "left",
    nw = "se",
    ne = "sw",
    sw = "ne",
    se = "nw",
}
-- Place, direction and length of every edge, and place, first angle and arc of
-- every point. The arc of a point is measured at the distance `reach`.
local edges = {
    top = { 64, 78, 1, 0, pi / 2, 1152 },
    bottom = { 64, 642, 1, 0, -pi / 2, 1152 },
    left = { 70, 648, 0, -1, 0, 576 },
    right = { 1210, 648, 0, -1, pi, 576 },
}
local points = {
    center = { 640, 360, 0, 2 * pi, 250 },
    nw = { 76, 84, 0, pi / 2, 560 },
    ne = { 1204, 84, pi / 2, pi / 2, 560 },
    sw = { 76, 636, -pi / 2, pi / 2, 560 },
    se = { 1204, 636, pi, pi / 2, 560 },
    rover = { 640, 92, 0, pi, 330 },
    under = { 640, 628, pi, pi, 330 },
}

--- Where the machine of a theme stands. The rover walks with the melody.
function T.at(theme, tune)
    local from = theme.from
    if from == "rover" then
        return 260 + 760 * tune, 104
    end
    local p = ({
        top = { 640, 106 },
        bottom = { 640, 614 },
        left = { 104, 360 },
        right = { 1176, 360 },
        sides = { 104, 360 },
        ends = { 640, 106 },
        center = { 640, 360 },
        corners = { 118, 124 },
    })[from]
    return p[1], p[2]
end

--- Doubled places have a second body.
function T.twin(theme)
    if theme.from == "sides" then
        return 1176, 360
    elseif theme.from == "ends" then
        return 640, 614
    elseif theme.from == "corners" then
        return 1162, 124
    end
end

--- A body in the middle of the room is hot, so nobody can sit in it.
function T.core(themes, name)
    if name ~= "duet" and themes[name].from == "center" then
        return { 640, 360, 44 }
    end
    return (name == "duet" and (themes.main.from == "center" or themes.chorus.from == "center"))
            and { 640, 360, 44 }
        or nil
end

local lead = {
    top = "FALLING",
    bottom = "RISING",
    left = "SWEEPING",
    right = "CHARGING",
    sides = "CLASHING",
    ends = "CLOSING",
    center = "BLOOMING",
    corners = "CROSSED",
    rover = "WANDERING",
}
local noun = {
    flat = { comb = "RAIN", door = "GATE", doors = "TWIN GATE" },
    arrow = { comb = "ARROWS", door = "SPEAR", doors = "FORK" },
    melody = { comb = "SONG", door = "TIDE", doors = "WAVES" },
    steps = { comb = "STAIRS", door = "TOWER", doors = "STEPS" },
}
local flying = {
    turn = { "TURNING", "It turns on the beat" },
    ["return"] = { "RETURNING", "It comes back" },
    hover = { "HOVERING", "It waits in the air, then goes on" },
    snake = { "WINDING", "Follow its bends" },
    swirl = { "CURLING", "Fly around with it" },
}
function T.name(theme)
    return (flying[theme.flight] and flying[theme.flight][1] or lead[theme.from])
        .. " "
        .. noun[theme.front][theme.ways]
end
function T.hint(theme, quick)
    if flying[theme.flight] then
        return flying[theme.flight][2]
    elseif quick then
        return theme.ways == "comb" and "Sway with the song" or "The way out swings with the bars"
    elseif theme.ways == "comb" then
        return theme.from == "rover" and "It walks with the melody" or "Sway with the melody"
    elseif theme.from == "center" then
        return "The melody turns the way out"
    elseif edges[theme.from] and edges[theme.from][3] == 1 or theme.from == "ends" then
        return "High notes open the right, low notes the left"
    end
    return "High notes open the top, low notes the bottom"
end

--- What the banner says when a theme enters.
function T.info(themes, name)
    if name == "duet" then
        return { name = "THE WHOLE SONG", hint = "Both themes play together" }
    end
    return { name = T.name(themes[name]), hint = T.hint(themes[name], themes.quick) }
end

--- Broken or old files are ignored, so a level always starts.
function T.valid(x)
    local function one(list, v)
        for _, k in ipairs(list) do
            if k == v then
                return true
            end
        end
    end
    local function number(v, lo, hi)
        return type(v) == "number" and v >= lo and v <= hi
    end
    return type(x) == "table"
        and one(T.from, x.from)
        and one(T.front, x.front)
        and one(T.ways, x.ways)
        and one(T.flight, x.flight)
        and one(T.grow, x.first)
        and one(T.grow, x.second)
        and one(T.strikes, x.strike)
        and one({ "drums", "bass", "vocals", "other" }, x.lead)
        and number(x.bend, 0, 240)
        and number(x.tilt, -0.4, 0.4)
        and number(x.waves, 1, 6)
        and number(x.every, 1, 4)
        and (x.pace == nil or number(x.pace, 80, 300))
        and (x.from ~= "rover" or x.ways == "comb")
end

-- Themes of another version are designed again.
T.version = 3
function T.file(id)
    return "themes18-" .. id .. ".json"
end
--- A quick estimate hears less than the full analysis.
function T.quick(c)
    return c.version ~= "htdemucs-1"
end
--- Themes from the save folder. Those made from a quick estimate only count until
-- the full map of the song is there.
local function saved(c)
    local fs = love and love.filesystem
    if not (fs and fs.read and fs.getInfo and fs.getInfo(T.file(c.audioId))) then
        return
    end
    local ok, x = pcall(json.decode, fs.read(T.file(c.audioId)))
    if ok and type(x) == "table" and x.version == T.version and (T.quick(c) or not x.quick) then
        return x
    end
end

--- Songs that were designed before bring their themes along.
local known
--- The themes of the bundled songs by audio.
function T.shipped()
    if not known then
        local ok, list = pcall(function()
            local path, bytes = "assets/themes.json"
            if love and love.filesystem and love.filesystem.read then
                bytes = love.filesystem.read(path)
            else
                local f = io.open("src/game/" .. path, "rb")
                bytes = f and f:read("*a")
                if f then
                    f:close()
                end
            end
            return json.decode(bytes)
        end)
        known = ok and type(list) == "table" and list or {}
    end
    return known
end
--- All songs the AI has written for on this computer. A new one should differ from them.
function T.all()
    local list = {}
    for id, x in pairs(T.shipped()) do
        list[id] = x
    end
    local fs = love and love.filesystem
    for _, name in ipairs(fs and fs.getDirectoryItems and fs.getDirectoryItems("") or {}) do
        local id = name:match("^themes18%-(%x+)%.json$")
        if id then
            local ok, x = pcall(json.decode, fs.read(name))
            if
                ok
                and type(x) == "table"
                and x.version == T.version
                and type(x.contour) == "table"
                and T.valid(x.main)
                and T.valid(x.chorus)
            then
                list[id] = x
            end
        end
    end
    return list
end
function T.attach(c)
    if c.themes ~= nil or type(c.audioId) ~= "string" then
        return
    end
    local x = saved(c) or T.shipped()[c.audioId]
    if x and x.none then
        -- The search found nothing fair, so it need not run again.
        c.themes = false
    elseif
        x
        and type(x.contour) == "table"
        and T.valid(x.main)
        and T.valid(x.chorus)
        and T.valid(x.bridge)
    then
        c.themes = x
    end
end

local function span(theme)
    local from = ({ sides = "left", ends = "top", corners = "nw" })[theme.from] or theme.from
    local e = edges[from]
    if e then
        return e[6]
    end
    local p = points[from]
    return p[4] * p[5]
end

--- How wide the ways of a theme are, for a promised gap. Half of a wall always stays.
function T.open(theme, gap)
    local long = span(theme)
    return theme.ways == "doors" and min(1.3 * gap, 0.26 * long) or min(1.55 * gap, 0.52 * long)
end

--- Put the ways of one wave where its phrase wants them. They swing as far as the
-- ship can follow with ease, so nobody stands still and nobody has to rush.
function T.place(q, mode, plan)
    local far = mode.steer * 430 * q.long / (2 * pi)
    local theme = q.theme
    if theme and theme.ways ~= "comb" then
        local long, open = span(theme), T.open(theme, q.gap)
        local wide = long - open
        local most = 0.5
        if plan and (long == 1152 or long == 576) then
            -- The way out never lies behind a wall of the room, as long as the wave flies.
            local w, h = Chamber.least(plan, q.time, q.time + (long == 1152 and 576 or 1152) / q.speed)
            most = min(0.5, max(0, (long == 1152 and w or h) - open / 2 - 8) / wide)
        end
        q.door = 0.5 + min(most, far / wide) * q.sway
    end
    q.slide = min(far, 0.55 * (q.gap + 2 * T.stroke)) * q.sway
end

--- Where a machine sings from and which way: place, middle angle, and how far it turns
-- to either side. Pairs of sources answer each other line by line.
function T.mouth(theme, line, tune)
    local one = line % 2 == 1
    local from = ({
        sides = one and "left" or "right",
        ends = one and "top" or "bottom",
        corners = one and "nw" or "ne",
    })[theme.from] or theme.from
    if from == "center" then
        local angle = (line % 4) * pi / 2 + pi / 4
        return 640 + 52 * cos(angle), 360 + 52 * sin(angle), angle, 0.8
    elseif from == "rover" then
        return 260 + 760 * tune, 128, pi / 2, 0.95
    elseif points[from] then
        local p = points[from]
        return p[1], p[2], p[3] + p[4] / 2, 0.55
    end
    local e = edges[from]
    local middle = e[3] == 1 and { 640, e[2] } or { e[1], 360 }
    -- A high voice always points up, or to the right.
    local side = (from == "right" or from == "bottom") and -1 or 1
    return middle[1], middle[2], e[5], side * (e[3] == 1 and 0.95 or 0.5)
end

--- The front of a wave: how far a shot stays behind, from 0 to 1.
local function profile(theme, mark, u)
    if theme.front == "arrow" then
        return abs(2 * (u * theme.waves % 1) - 1)
    elseif theme.front == "melody" then
        return 1 - Signature.outline(mark, u * theme.waves)
    elseif theme.front == "steps" then
        return floor((u * theme.waves % 1) * 4) / 3
    end
    return 0
end

-- Shots fly in strokes of three, `T.stroke` apart, so the eye sees a line and not
-- single dots. The promised gap lies between two strokes. Walls are closed.
T.stroke = 27
local function wall(gap)
    return max(27, 0.3 * gap)
end
--- How far one wave flies before the next may follow, or the fronts blur.
function T.pace(theme)
    if theme.pace then
        return theme.pace
    end
    -- A wave that stands still must be gone before the next one stands there.
    return (theme.ways == "comb" and 125 or 190) + (theme.flight == "hover" and 60 or 0)
end

-- Where a wave bends: the distance from its start, the new direction, and whether every
-- shot counts from its own entry. Otherwise all of them bend at the same moment.
local reaches = { top = 290, bottom = 290, left = 480, right = 480, center = 230 }
local function bends(theme, q, from)
    local kind, beat = theme.flight, q.unit and q.speed * q.unit
    local reach = reaches[from] or 330
    local side = floor((q.step - 1) / 2) % 2 == 0 and 1 or -1
    -- All shots jump on the beat, so that is when they bend.
    local function at(far)
        return beat and max(1, floor(far / beat + 0.7)) * beat or far
    end
    if kind == "turn" then
        return { { at(reach), 0.95 * side } }
    elseif kind == "return" then
        return { { at(1.4 * reach), pi } }
    elseif kind == "hover" then
        local far = at(0.85 * reach)
        return {
            { far, 0, stop = true },
            { far + (beat and max(1, floor(120 / beat + 0.5)) * beat or 100), 0 },
        }
    elseif kind == "snake" then
        local list = {}
        for k = 1, 5 do
            list[k] = { at(200 * k - 110), (k % 2 == 1 and 0.7 or -0.7) * side, true }
        end
        return list
    elseif kind == "swirl" then
        local list, way = {}, q.level > 2 and side or 1
        for k = 1, 4 do
            list[k] = { at(85 * k), 0.3 * k * way, true }
        end
        return list
    end
end

--- One shot with all its bends. Every stretch is a straight ray of its own.
local function launch(e, q, b, path, add)
    local wait = b[4] / q.speed
    add(e, b[1], b[2], b[3], q.speed, "orb", wait > 0 and { clock = e.origin + wait, wait = wait } or nil)
    local shot, x, y, angle, last, pace = e.shots[#e.shots], b[1], b[2], b[3], wait, q.speed
    for _, k in ipairs(path or {}) do
        local t = (k[3] and wait or 0) + k[1] / q.speed
        if t > last + 0.01 then
            x, y = x + cos(angle) * (t - last) * pace, y + sin(angle) * (t - last) * pace
            if x < 60 or x > 1220 or y < 68 or y > 652 then
                return
            end
            angle, last, pace = b[3] + k[2], t, k.stop and 0 or q.speed
            shot.out = e.origin + t
            add(e, x, y, angle, pace, "orb", { clock = e.origin + t, wait = t })
            shot.heir = e.shots[#e.shots]
            shot = shot.heir
            shot.bent = true
        end
    end
end

--- One wave of a theme. `slide` is how far the melody has pushed, in pixels.
function T.wave(e, q, mark, slide, tune, add)
    local theme, list = q.theme, {}
    local odd = q.step % 2 == 1
    local function has(name)
        return q.level > 1 and theme.first == name or q.level > 2 and theme.second == name
    end
    local from = ({
        sides = odd and "left" or "right",
        ends = odd and "top" or "bottom",
        corners = odd and "nw" or "ne",
    })[theme.from] or theme.from
    local turned = has("mirror") and floor((q.step - 1) / 2) % 2 == 1
    if turned then
        from = opposite[from] or from == "rover" and "under" or from
    end
    local tilt = has("sway") and odd and -theme.tilt or theme.tilt
    local gap, door = q.gap, T.open(theme, q.gap)
    local comb = theme.ways == "comb"
    local bend = theme.bend * (q.curve or 1)
    local function free(w, long)
        if comb then
            return true
        end
        local round = from == "center"
        local at = round and q.door * long or q.door * (long - door) + door / 2
        for k = 0, theme.ways == "doors" and 1 or 0 do
            local d = abs(w - (at + k * long / 2) % long)
            if round then
                d = min(d, long - d)
            end
            if d < door / 2 then
                return false
            end
        end
        return true
    end
    local function put(x, y, angle, behind)
        list[#list + 1] = { x, y, angle, behind }
        if has("echo") and not q.thin and q.step % 3 == 0 then
            list[#list + 1] = { x, y, angle, behind + 44 }
        end
    end
    local edge = edges[from]
    if edge then
        local long, angle =
            edge[6],
            edge[5] + (edge[3] == 1 and (edge[5] > 0 and -1 or 1) or (edge[5] == 0 and -1 or 1)) * tilt
        local step = (comb and gap + 2 * T.stroke or wall(gap)) / cos(tilt)
        local side = comb and 1 or 0
        -- A slanted front reaches past the corners, or they would stay empty.
        local past = (edge[3] == 1 and 576 or 1152) * abs(tan(tilt))
        local w = -past + (comb and slide or 0) % step
        local i = 0
        local function shot(at)
            if at > 8 - past and at < long + past - 8 and free(at, long) then
                local x, y = edge[1] + edge[3] * at, edge[2] + edge[4] * at
                local dx, dy, wait = cos(angle), sin(angle), 0
                -- Shots from beyond a corner enter through the wall next to it.
                if x < 70 and dx > 0.01 then
                    wait = (70 - x) / dx
                elseif x > 1210 and dx < -0.01 then
                    wait = (1210 - x) / dx
                elseif y < 78 and dy > 0.01 then
                    wait = (78 - y) / dy
                elseif y > 642 and dy < -0.01 then
                    wait = (642 - y) / dy
                end
                x, y = x + dx * wait, y + dy * wait
                if x > 66 and x < 1214 and y > 74 and y < 646 then
                    put(x, y, angle, wait + bend * profile(theme, mark, max(0, min(0.999, at / long))))
                end
            end
        end
        while w < long + past + step do
            i = i + 1
            if not (q.thin and comb and long > 3 * step and (i + q.step) % 2 == 0) then
                for j = -side, side do
                    shot(w + j * T.stroke / cos(tilt))
                end
            end
            w = w + step
        end
    else
        local p = points[from]
        local x, y = p[1], p[2]
        if theme.from == "rover" then
            x = 260 + 760 * tune
        end
        local reach, round = p[5], from == "center"
        local n = max(3, floor(p[4] * reach / (comb and gap + 2 * T.stroke or wall(gap)) + 0.5))
        local size = p[4] / n
        local spin = comb and (turned and -1 or 1) * slide / reach or 0
        -- A slanted theme turns a little further with every wave.
        spin = spin + (comb and tilt * (q.sway and 2 * q.sway or q.step) or 0)
        for i = 0, n - 1 do
            for j = comb and -1 or 0, comb and 1 or 0 do
                local u = (i * size + spin) % p[4] + j * T.stroke / reach
                local inside = round or u >= 0 and u <= p[4]
                if
                    inside
                    and free(u * reach, p[4] * reach)
                    and not (q.thin and comb and n > 5 and (i + q.step) % 2 == 0)
                then
                    local a = p[3] + u
                    put(x + 44 * cos(a), y + 44 * sin(a), a, bend * profile(theme, mark, (u / p[4]) % 1))
                end
            end
        end
    end
    -- Shots that leave later stand later in the list.
    table.sort(list, function(a, b)
        if a[4] ~= b[4] then
            return a[4] < b[4]
        end
        return a[1] < b[1] or a[1] == b[1] and a[2] < b[2]
    end)
    local path = bends(theme, q, from)
    for _, b in ipairs(list) do
        launch(e, q, b, path, add)
    end
    if theme.flight ~= "straight" then
        for i, b in ipairs(e.shots) do
            b.order = i
        end
        table.sort(e.shots, function(a, b)
            local s, t = a.from or e.origin, b.from or e.origin
            return s < t or s == t and a.order < b.order
        end)
        for i, b in ipairs(e.shots) do
            b.order = i
        end
    end
end

return T
