local D = {}

-- Rolling observations use arena-relative coordinates, never future player input.
function D.observe(a)
    local d, t, p = a.director, a.time, a.player
    if a.silent or a.noAI then
        d.samples = {}
        d.anchor = nil
        d.style = "listening"
        d.vx, d.vy = 0, 0
        d.recovery = false
        return
    end
    local h = d.samples
    if h[1] and t < h[#h].time + 0.09999 then
        return
    end
    h[#h + 1] = { time = t, x = p.x, y = p.y, hits = a.memory.hits, edge = 90 }
    while t - h[1].time > 15 do
        table.remove(h, 1)
    end
    local edge, center, length, right, left = 0, 0, 0, 0, 0
    for i, v in ipairs(h) do
        if math.min(v.x - 64, 1216 - v.x, v.y - 72, 648 - v.y) < v.edge then
            edge = edge + 1
        end
        if math.abs(v.x - 640) < 200 and math.abs(v.y - 360) < 120 then
            center = center + 1
        end
        if i > 1 then
            local x, y = v.x - h[i - 1].x, v.y - h[i - 1].y
            length = length + math.sqrt(x * x + y * y)
            if x > 8 then
                right = right + 1
            elseif x < -8 then
                left = left + 1
            end
        end
    end
    local prev = h[math.max(1, #h - 3)]
    local dt = math.max(0.1, t - prev.time)
    d.vx, d.vy = (p.x - prev.x) / dt, (p.y - prev.y) / dt
    if not d.anchor or (p.x - d.anchor.x) ^ 2 + (p.y - d.anchor.y) ^ 2 > 10000 then
        d.anchor = h[#h]
    end
    d.recovery = not a.noAssist and a.memory.hits - h[math.max(1, #h - 40)].hits >= 2
    d.style = d.recovery and "recovering"
        or t - d.anchor.time >= 4 and "camping"
        or #h < 10 and "listening"
        or right > #h * 0.52 and "right drift"
        or left > #h * 0.52 and "left drift"
        or edge > #h * 0.55 and "edge"
        or center > #h * 0.65 and "center"
        or length > 1200 and (p.x - h[1].x) ^ 2 + (p.y - h[1].y) ^ 2 < (length * 0.4) ^ 2 and "circle"
        or "moving"
end

return D
