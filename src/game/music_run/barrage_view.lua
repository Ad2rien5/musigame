local B = require("music_run.barrage")
local sim = require("music_run.runtime")
local g = love.graphics
local V = {}
local pi = math.pi
local function crown(x, y, t, level, pulse, scale)
    g.push("all")
    g.translate(x, y)
    g.scale(scale, scale)
    g.setColor(0.42, 0.12, 1, 0.16)
    g.circle("fill", 0, 0, 38 + 12 * pulse)
    for side = -1, 1, 2 do
        g.push()
        g.scale(side, 1)
        for j = 1, 2 + math.floor(level / 2) do
            local w = 24 + 10 * j
            local lift = -5 - 6 * j + 6 * math.sin(3 * t + j * 0.55) - pulse * 7
            g.setColor(0.18, 0.09, 0.38)
            g.polygon("fill", 14, 3, w, lift, w - 7, lift + 16, 20, 16)
            g.setColor(0.51 + 0.09 * j, 0.38, 0.99)
            g.line(15, 3, w, lift, w - 7, lift + 16, 20, 16)
        end
        g.pop()
    end
    g.setColor(0.09, 0.04, 0.22)
    g.polygon("fill", 0, 29, -26, -4, -16, -23, 16, -23, 26, -4)
    g.setColor(0.82, 0.61, 1)
    g.setLineWidth(2)
    g.polygon("line", 0, 29, -26, -4, -16, -23, 16, -23, 26, -4)
    g.rotate(t * 0.8)
    for j = 0, 3 do
        g.arc("line", "open", 0, 0, 15 + 4 * pulse, j * pi / 2, j * pi / 2 + 1.12)
    end
    g.setColor(1, 0.32, 0.61)
    g.circle("fill", 0, 0, 7 + 5 * pulse)
    g.setColor(1, 0.94, 1)
    g.circle("fill", 0, 0, 4)
    g.pop()
end
function V.boss(a)
    local t = a.time
    local pulse = sim.value(a.chart, "pulse", t)
    local x, y = B.boss(a.chart, t, sim.value)
    crown(x, y, t, a.level, pulse, 1)
    for _, e in ipairs(a.active) do
        local dt = t - e.time
        if dt >= 0 and dt < 0.19 and not e.held and e.barrage then
            local u = dt / 0.19
            g.setColor(1, 0.67, 0.95, 1 - u)
            g.setLineWidth(2)
            for i = 1, e.kind == "side" and 2 or 1 do
                local b = e.shots[i]
                if b and e.kind ~= "crystal" then
                    g.circle("line", b.x, b.y, 6 + u * 30)
                end
            end
        end
    end
    for _, e in ipairs(a.active) do
        if e.kind == "side" and t <= e.time + 0.7 then
            for side = -1, 1, 2 do
                local u, w = B.wing(side, t)
                crown(u, w, t, 1, pulse, 0.58 * math.min(1, (t - e.time + 0.96) * 3, (e.time + 0.7 - t) * 3))
            end
            break
        end
    end
end
function V.draw(a, e, h, pre, color)
    local k = e.kind
    local delay = e.time - a.time
    if pre then
        g.setColor(1, 0.72, 0.24, 0.38)
        g.setLineWidth(1)
        for i, b in ipairs(e.shots) do
            local length = k == "needle" and 1300 or k == "crystal" and 85 or 40
            if k == "needle" or k == "crystal" or i % 3 == 1 then
                g.line(b.x, b.y, b.x + b.dx * length, b.y + b.dy * length)
            end
            if i == 1 or (k == "side" and i == 2) then
                g.circle("line", b.x, b.y, 10 + delay * 26)
            end
        end
        return
    end
    -- Echo the sampled path instead of drawing a straight tail on curling shots.
    local trail
    if not e.held and (k == "helix" or k == "spiral" or k == "butterfly") then
        trail = sim.shape(a.chart, e, math.max(e.time, a.time - 0.105)).shots
    end
    for i, b in ipairs(h.shots) do
        if
            b.x > 42
            and b.x < 1238
            and b.y > 50
            and b.y < 670
            and (k ~= "mine" or delay < -0.75 or i == 1)
        then
            if trail then
                g.setColor(1, 0.24, 0.53, 0.42)
                g.line(trail[i].x, trail[i].y, b.x, b.y)
            end
            g.push()
            g.translate(b.x, b.y)
            g.rotate(math.atan2(b.dy, b.dx))
            g.setColor(color[1], color[2], color[3], 0.19)
            g.circle("fill", 0, 0, 10, 12)
            g.setColor(color[1], color[2], color[3], 0.52)
            if not trail then
                g.line(-4, 0, k == "needle" and -28 or -12, 0)
            end
            g.setColor(color)
            if k == "needle" then
                g.polygon("fill", 11, 0, -8, -6, -5, 0, -8, 6)
            elseif k == "crystal" then
                g.polygon("fill", 10, 0, 0, -6, -10, 0, 0, 6)
            elseif k == "rings" then
                g.circle("line", 0, 0, 6)
            elseif k == "butterfly" then
                g.ellipse("fill", 0, -3, 6, 4)
                g.ellipse("fill", 0, 3, 6, 4)
            elseif k == "nova" or k == "mine" then
                g.rotate(a.time * 3)
                if k == "mine" and delay >= -0.75 then
                    g.circle("line", 0, 0, 8 + 27 * (0.75 + delay))
                end
                for _ = 1, 4 do
                    g.polygon("fill", 0, -4, 9, 0, 0, 4)
                    g.rotate(pi / 2)
                end
            elseif k == "side" then
                g.rectangle("fill", -6, -6, 12, 12, 3)
            elseif k == "helix" then
                g.circle("fill", 0, 0, 7)
                g.circle("fill", -8, 0, 3)
            else
                g.ellipse("fill", 0, 0, 8, 5)
            end
            g.setColor(1, 0.95, 0.88)
            g.circle("fill", 0, 0, 3, 10)
            g.pop()
        end
    end
end
return V
