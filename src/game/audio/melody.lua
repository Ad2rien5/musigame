-- A light ear for songs without the full analysis. A voice stands in the middle of
-- the stereo picture and has harmonics, a snare has neither. From that it estimates
-- the melody, the voice and the rest of the music, 25 times per second. It listens to
-- every second frame and fills in the others.
local N, half = 1024, 512
local floor, sqrt, log, max, min = math.floor, math.sqrt, math.log, math.max, math.min
local window, rev, c, s = {}, {}, {}, {}
for i = 0, N - 1 do
    local j, v = 0, i
    for _ = 1, 10 do
        j = j * 2 + v % 2
        v = floor(v / 2)
    end
    rev[i] = j
    window[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (N - 1))
    c[i], s[i] = math.cos(2 * math.pi * i / N), -math.sin(2 * math.pi * i / N)
end

local function fft(x, y)
    local size = 2
    while size <= N do
        local step, wide = N / size, size / 2
        for j = 0, wide - 1 do
            local co, si = c[j * step], s[j * step]
            for a = j, N - 1, size do
                local b = a + wide
                local u, v = x[b] * co - y[b] * si, x[b] * si + y[b] * co
                x[b], y[b] = x[a] - u, y[a] - v
                x[a], y[a] = x[a] + u, y[a] + v
            end
        end
        size = size * 2
    end
end

--- Scale a curve so that its loud moments are near one.
local function level(list)
    local sorted = {}
    for i, v in ipairs(list) do
        sorted[i] = v
    end
    table.sort(sorted)
    local top = max(1e-6, sorted[max(1, floor(0.95 * #sorted))] or 1)
    for i, v in ipairs(list) do
        list[i] = min(1, v / top)
    end
    return list
end

--- `sound` is decoded audio. Returns one value per frame for every layer.
return function(sound, progress)
    local rate, channels, frames = sound:getSampleRate(), sound:getChannelCount(), sound:getSampleCount()
    local stride = max(1, floor(rate / 11000))
    local bin = rate / stride / N
    local out = { pitch = {}, vocals = {}, other = {}, bass = {}, drums = {} }
    local x, y, prev, held = {}, {}, {}, 0.5
    local count = floor(frames / rate * 25)
    -- A melody lies between 130 and 1000 Hz, its harmonics help to find it.
    local low, high = floor(130 / bin), floor(1000 / bin)
    local bassTop, top = floor(170 / bin), min(half - 1, floor(4200 / bin))
    local mid, side = {}, {}
    for k = 0, count + 1, 2 do
        local at = floor(k * rate / 25) - half * stride
        for i = 0, N - 1 do
            local p = at + i * stride
            local l, r = 0, 0
            if p >= 0 and p + stride <= frames then
                -- The mean of the skipped samples keeps high tones from folding down.
                for q = p, p + stride - 1 do
                    local a = sound:getSample(q, 1)
                    l, r = l + a, r + (channels == 2 and sound:getSample(q, 2) or a)
                end
            end
            x[rev[i]], y[rev[i]] = l * window[i] / stride, r * window[i] / stride
        end
        fft(x, y)
        local bass, rise, sum = 0, 0, 0
        for b = 1, top do
            -- Two real signals share one transform.
            local n = N - b
            local lr, li = 0.5 * (x[b] + x[n]), 0.5 * (y[b] - y[n])
            local rr, ri = 0.5 * (y[b] + y[n]), 0.5 * (x[n] - x[b])
            mid[b] = 0.5 * sqrt((lr + rr) ^ 2 + (li + ri) ^ 2)
            side[b] = 0.5 * sqrt((lr - rr) ^ 2 + (li - ri) ^ 2)
            local all = mid[b] + side[b]
            rise = rise + max(0, all - (prev[b] or all))
            prev[b] = all
            bass = bass + (b <= bassTop and all or 0)
            sum = sum + (b > bassTop and all or 0)
        end
        -- The strongest tone whose harmonics sound, too, heard from the middle.
        local best, tone = 0, nil
        for b = low, high do
            local m = mid[b]
            if m > mid[b - 1] and m >= mid[b + 1] then
                local score = max(0, m - 0.7 * side[b])
                    + 0.7 * max(mid[2 * b - 1], mid[2 * b], mid[2 * b + 1])
                    + 0.5 * max(mid[min(top, 3 * b - 1)], mid[min(top, 3 * b)], mid[min(top, 3 * b + 1)])
                if score > best then
                    best, tone = score, b
                end
            end
        end
        local voice = 0
        if tone then
            local a, m, z = mid[tone - 1], mid[tone], mid[tone + 1]
            local f = (tone + 0.5 * (a - z) / min(-1e-9, a - 2 * m + z)) * bin
            local p = max(0, min(1, log(f / 130) / log(1000 / 130)))
            for h = 1, 6 do
                local b = min(top, h * tone)
                voice = voice + max(0, mid[b] - 1.2 * side[b])
            end
            if voice > 0.1 * sum then
                held = p
            end
        end
        for name, v in pairs({
            pitch = held,
            vocals = voice,
            other = max(0, sum - 2 * voice),
            bass = bass,
            drums = rise,
        }) do
            local list = out[name]
            if k > 0 then
                list[k] = 0.5 * (list[k - 1] + v)
            end
            if k <= count then
                list[k + 1] = v
            end
        end
        if progress and k % 100 == 0 then
            progress(min(1, k / count))
        end
    end
    for _, name in ipairs({ "vocals", "other", "bass", "drums" }) do
        level(out[name])
    end
    -- Short slips to another octave are not part of a tune.
    local raw = out.pitch
    out.pitch = {}
    for i = 1, #raw do
        local near = {}
        for k = -4, 4 do
            near[#near + 1] = raw[max(1, min(#raw, i + k))]
        end
        table.sort(near)
        out.pitch[i] = near[5]
    end
    return out
end
