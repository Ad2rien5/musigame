local Menu = require("front.menu")
local Face = require("front.face")
local Score = require("music_run.score")
local Tour = require("music_run.tour")
-- The map of the tour: four cities, one road. Below it the chosen stop.
local g = love.graphics
local label = Menu.label
local M = {}
local width = 300
local spots

--- Where every stop lies. The road runs down one city and up the next.
function M.spots()
    if spots then
        return spots
    end
    spots = {}
    for c, city in ipairs(Tour.cities) do
        for i, id in ipairs(city.songs) do
            local n = #city.songs
            -- A boss is bigger than the others, so it gets more of the way.
            local u = i == n and 1 or 0.69 * (i - 1) / (n - 2)
            spots[#spots + 1] = {
                id = id,
                city = c,
                boss = i == n,
                x = 40 + width * (c - 0.5) + (i % 2 == 0 and 44 or -44),
                y = c % 2 == 0 and 442 - 220 * u or 208 + 228 * u,
            }
        end
    end
    return spots
end

local function road(a, b, done)
    g.setColor(done and Face.mint or { 0.25, 0.26, 0.42 })
    g.setLineWidth(done and 4 or 3)
    if a.city == b.city then
        g.line(a.x, a.y, b.x, b.y)
    else
        g.line(love.math.newBezierCurve(a.x, a.y, a.x + 110, a.y, b.x - 110, b.y, b.x, b.y):render())
    end
    g.setLineWidth(1)
end

function M.draw(s)
    Face.clear()
    local t = s.effects and love.timer.getTime() or 0
    local list, stars, passed = M.spots(), 0, 0
    local byId = {}
    for _, e in ipairs(s.catalog) do
        byId[e.id] = e
        stars = stars + Score.total(s.ranks, Face.digest(e)).count
    end
    for c, city in ipairs(Tour.cities) do
        local x, done = 40 + width * (c - 1), Tour.passed(s.ranks, c)
        passed = passed + (done and 1 or 0)
        local here = list[s.cursor].city == c
        g.setColor(here and { 0.09, 0.1, 0.2 } or { 0.06, 0.063, 0.135 })
        g.rectangle("fill", x + 6, 92, width - 12, 404, 14)
        label(24, city.name, x, 106, done and Face.mint or nil, width)
        label(16, city.idea, x, 138, here and Face.gold or Face.dim, width)
    end
    label(36, "Tour", 60, 32)
    label(
        16,
        string.format("%d of %d stars          %d of %d cities", stars, 9 * #list, passed, #Tour.cities),
        0,
        48,
        Face.dim,
        1220,
        "right"
    )
    local goal = Tour.next(s.ranks, function(id)
        return Face.digest(byId[id])
    end)
    for i = 1, #list - 1 do
        road(list[i], list[i + 1], Score.total(s.ranks, Face.digest(byId[list[i].id])).done)
    end
    for i, p in ipairs(list) do
        local e, on = byId[p.id], i == s.cursor
        local sum = Score.total(s.ranks, Face.digest(e))
        local r = p.boss and 46 or 24
        g.setColor(on and { 0.1, 0.24, 0.28 } or { 0.075, 0.08, 0.165 })
        g.circle("fill", p.x, p.y, r)
        if p.boss then
            Face.machine(e.card, p.x, p.y, 0.52, t + i, 0, sum.done and 1 or 0.6)
        else
            label(19, tostring(i), p.x - 30, p.y - 11, sum.done and Face.mint or nil, 60)
        end
        -- Nine short arcs, one for every star.
        g.setLineWidth(4)
        for k = 1, 9 do
            local u = -math.pi / 2 + 2 * math.pi * (k - 1) / 9
            g.setColor(k <= sum.count and Face.gold or { 0.27, 0.28, 0.44 })
            g.arc("line", "open", p.x, p.y, r + 5, u + 0.08, u + 2 * math.pi / 9 - 0.08, 8)
        end
        g.setLineWidth(2)
        if on then
            g.setColor(1, 1, 1)
            g.circle("line", p.x, p.y, r + 13)
        end
        if p.id == goal then
            local beat = 0.5 + 0.5 * math.sin(4 * t)
            g.setColor(Face.mint[1], Face.mint[2], Face.mint[3], 0.4 + 0.6 * beat)
            g.circle("line", p.x, p.y, r + 18 + 4 * beat)
            label(14, "NEXT", p.x + r + 28, p.y - 8, Face.mint)
        end
        g.setLineWidth(1)
    end
    local p = list[s.cursor]
    local e, city = byId[p.id], Tour.cities[p.city]
    g.setColor(Face.panel)
    g.rectangle("fill", 46, 510, 1188, 142, 14)
    label(24, Menu.fit(24, e.name, 370), 72, 524)
    label(16, e.artist .. "   ·   " .. Menu.clock(e.card.length), 72, 556, Face.dim)
    Face.level(76, 590, e.card.difficulty)
    label(14, p.boss and "BOSS" or "", 160, 583, Face.pink)
    local _, ask = Score.goal(s.ranks, Face.digest(e))
    label(16, ask, 72, 614, Face.gold)
    label(16, city.idea, 440, 524, Face.mint, 290, "left")
    label(14, city.text, 440, 550, Face.dim, 280, "left")
    if p.boss then
        local done = Tour.passed(s.ranks, p.city)
        Menu.tick(450, 622, done and Face.mint or nil)
        label(14, city.task.text, 468, 615, done and Face.mint or nil)
    end
    Face.stars(s, Face.digest(e), 742, 550, 146)
    label(
        16,
        "Enter   Play          Arrows   Travel          L   Mode          M   "
            .. (s.preview and "Stop" or "Listen")
            .. "          Esc   Back",
        0,
        676,
        Face.mint,
        1280
    )
end

--- The closest stop in a direction.
function M.toward(from, dx, dy)
    local list, best, least = M.spots(), nil, math.huge
    local p = list[from]
    for i, q in ipairs(list) do
        local x, y = q.x - p.x, q.y - p.y
        local along, across = x * dx + y * dy, math.abs(x * dy - y * dx)
        if i ~= from and along > 20 and along + 2 * across < least then
            best, least = i, along + 2 * across
        end
    end
    return best or from
end

function M.click(s, x, y)
    for i, p in ipairs(M.spots()) do
        if (x - p.x) ^ 2 + (y - p.y) ^ 2 < (p.boss and 60 or 38) ^ 2 then
            local again = s.cursor == i
            s.cursor = i
            return again and "select" or "listen"
        end
    end
    local mode = Face.modeAt(x, y, 742, 550, 146)
    if mode then
        return "setmode", mode
    elseif y > 660 then
        return x > 900 and "back" or "select"
    end
end

local keys = { ["return"] = "select", escape = "back", m = "preview", l = "mode" }
local ways = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }
function M.key(s, key)
    local way = ways[key]
    if way then
        s.cursor = M.toward(s.cursor, way[1], way[2])
        return "listen"
    end
    return keys[key]
end

return M
