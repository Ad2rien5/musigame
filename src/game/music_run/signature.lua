-- Every song writes its own bullet pattern. The melody draws its outline, the
-- drums choose which arms fire and the mix picks the family. Only the analysed
-- sound is used, so an unknown recording gets a signature the same way.
local S = {}
local pi, cos = math.pi, math.cos
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

-- Centre and spread of each share over 32 varied recordings. They only level the
-- scales, so the layer that stands out for this song decides.
local usual = {
    { "flower", "vocals", 0.233, 0.088 },
    { "spiral", "other", 0.308, 0.089 },
    { "wheel", "drums", 0.166, 0.053 },
    { "wave", "bass", 0.25, 0.069 },
    { "weave", "hat", 0.043, 0.015 },
}
local words = { "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN" }
S.sprite = { flower = "petal", spiral = "drop", wheel = "bead", wave = "scale", weave = "shard" }

function S.families(z)
    local sum, list = 1e-6, {}
    for _, f in ipairs(usual) do
        sum = sum + z[f[2]]
    end
    for i, f in ipairs(usual) do
        list[i] = { name = f[1], score = (z[f[2]] / sum - f[3]) / f[4] }
    end
    table.sort(list, function(a, b)
        return a.score > b.score or a.score == b.score and a.name < b.name
    end)
    return list
end

local function name(family, s)
    if family == "flower" then
        return words[s.arms] .. "-PETAL FLOWER"
    elseif family == "spiral" then
        return words[s.arms] .. "-ARM " .. (s.curl > 0 and "SPIRAL" or "COUNTER SPIRAL")
    elseif family == "wheel" then
        return words[#s.spokes] .. "-SPOKE WHEEL"
    elseif family == "wave" then
        return words[s.arms - 1] .. "-CREST WAVE"
    end
    return words[s.arms] .. "-STRAND WEAVE"
end

--- Read the outline from two bars of the climax and the rhythm from all bars.
function S.read(c, z, bars, hook, v)
    local s = { contour = {}, mask = {}, spokes = {} }
    -- The hook is where the lead moves the most.
    local best, from, to = -1, nil, nil
    for i, bar in ipairs(hook) do
        local stop = (hook[i + 1] or bar).stop
        local lo, hi, loud = 1, 0, 0
        for k = 0, 15 do
            local t = bar.time + (stop - bar.time) * k / 16
            local p = v(c, "pitch", t)
            lo, hi, loud = math.min(lo, p), math.max(hi, p), loud + v(c, "vocals", t) + v(c, "other", t)
        end
        local score = (hi - lo) * (0.2 + loud / 32)
        if score > best then
            best, from, to = score, bar.time, stop
        end
    end
    local raw, lo, hi, trend = {}, math.huge, -math.huge, 0
    for k = 1, 16 do
        raw[k] = v(c, "pitch", from + (to - from) * (k - 1) / 16)
    end
    for k = 1, 16 do
        local x = 0.25 * raw[(k - 2) % 16 + 1] + 0.5 * raw[k] + 0.25 * raw[k % 16 + 1]
        s.contour[k], lo, hi = x, math.min(lo, x), math.max(hi, x)
    end
    for k = 1, 16 do
        s.contour[k] = hi - lo > 1e-4 and (s.contour[k] - lo) / (hi - lo) or 0.5 + 0.5 * cos(pi * k / 8)
        trend = trend + (s.contour[k] - 0.5) * (k - 8.5)
    end
    -- One arm more than the turns the melody takes in two bars.
    local turns, first, last = 0, bars[1].time, bars[#bars].stop
    for t = first, last, 0.04 do
        local now = v(c, "pitch", t)
        turns = turns + (now > v(c, "pitch", t - 0.04) and now >= v(c, "pitch", t + 0.04) and 1 or 0)
    end
    local beats = 0
    for _, bar in ipairs(bars) do
        beats = beats + #bar.beats
    end
    s.arms = clamp(math.floor(1.5 + 8 * turns / math.max(1, beats)), 3, 8)
    s.curl = (trend >= 0 and 1 or -1) * clamp(0.07 + 0.012 * math.abs(trend), 0.08, 0.2)
    -- One round of the wheel is one bar of the drums.
    local order, top = {}, 1e-6
    for k = 1, 16 do
        local sum = 0
        for _, bar in ipairs(bars) do
            local t = bar.time + (bar.stop - bar.time) * (k - 1) / 16
            sum = sum + math.max(v(c, "kick", t), v(c, "snare", t), 0.6 * v(c, "hat", t), 0.4 * v(c, "onset", t))
        end
        s.mask[k], order[k], top = sum, k, math.max(top, sum)
    end
    table.sort(order, function(a, b)
        return s.mask[a] > s.mask[b] or s.mask[a] == s.mask[b] and a < b
    end)
    for i, k in ipairs(order) do
        s.mask[k] = s.mask[k] / top
        if i <= 5 or i <= 10 and s.mask[k] > 0.18 then
            s.spokes[#s.spokes + 1] = k
        end
    end
    table.sort(s.spokes)
    local list = S.families(z)
    s.family, s.second = list[1].name, list[2].name
    s.name, s.other = name(s.family, s), name(s.second, s)
    return s
end

--- Keep only spokes that stand at least `open` apart. The strong ones of the
-- drum rhythm stay, and the name counts what is really drawn.
function S.thin(s, open)
    local order, kept = {}, {}
    for i, k in ipairs(s.spokes) do
        order[i] = k
    end
    table.sort(order, function(a, b)
        return s.mask[a] > s.mask[b] or s.mask[a] == s.mask[b] and a < b
    end)
    for _, k in ipairs(order) do
        local free = true
        for _, o in ipairs(kept) do
            local d = math.abs(k - o)
            free = free and math.min(d, 16 - d) * pi / 8 > open
        end
        kept[#kept + 1] = free and k or nil
    end
    table.sort(kept)
    s.spokes = kept
    s.name, s.other = name(s.family, s), name(s.second, s)
end

--- The melody as a closed curve, repeated once per petal.
function S.outline(s, u)
    local n = (u % 1) * 16
    local k = math.floor(n)
    local a, b = s.contour[k % 16 + 1], s.contour[(k + 1) % 16 + 1]
    return a + (b - a) * (n - k)
end

--- One layer as { angle, delay, pace } per shot. Delay is in pixels behind the
-- front and pace scales the speed, so the drawing grows without losing shape.
function S.layer(s, family, star, number)
    local list, tau, shift = {}, 2 * pi, number % 2
    -- Many arms carry fewer shots each, so no song floods an easy level.
    local budget = 26 + 9 * star
    local function beads(arms, want)
        return math.max(2, math.min(want, math.floor(budget / arms + 0.5)))
    end
    local side = s.curl > 0 and 1 or -1
    local function add(u, delay, pace)
        list[#list + 1] = { u % tau, delay, pace or 1 }
    end
    if family == "flower" then
        local n = s.arms * math.max(5, beads(s.arms, 5 + star))
        for i = 0, n - 1 do
            local u = i / n
            add(tau * (u + 0.5 * shift / s.arms), 0, 0.64 + 0.36 * S.outline(s, u * s.arms))
        end
    elseif family == "spiral" then
        for i = 0, s.arms - 1 do
            for j = 0, beads(s.arms, 4 + star) - 1 do
                add(tau * i / s.arms + 2.4 * s.curl * number + s.curl * j, 27 * j)
            end
        end
    elseif family == "wheel" then
        for _, k in ipairs(s.spokes) do
            for j = 0, beads(#s.spokes, 2 + star) - 1 do
                add(tau * (k - 1) / 16 + side * tau * number / 32, 27 * j)
            end
        end
    elseif family == "weave" then
        for i = 0, s.arms - 1 do
            for j = 0, beads(2 * s.arms, 3 + star) - 1 do
                local u = tau * (i + 0.5 * shift) / s.arms
                add(u + 0.11 * j, 27 * j)
                if j > 0 then
                    add(u - 0.11 * j, 27 * j)
                end
            end
        end
    else
        -- Around the record the wave closes into a wide lobed ring.
        local n, crests = 18 + 5 * star, s.arms - 1
        for i = 0, n - 1 do
            local u = i / n
            add(tau * u, 95 * (1 - S.outline(s, u * crests + 0.5 * shift)))
        end
    end
    return list
end

--- The wave as a curtain: { x, delay }. Its lower edge is the melody.
function S.curtain(s, space, number)
    local list, n = {}, math.floor(1152 / space)
    for i = 0, n do
        local u = i / n
        local low = 110 * (1 - S.outline(s, u * (s.arms - 1) + 0.5 * (number % 2)))
        list[#list + 1] = { 64 + 1152 * u, low }
        list[#list + 1] = { 64 + 1152 * u, low + 27 }
    end
    return list
end
return S
