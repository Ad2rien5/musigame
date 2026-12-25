-- Radix-2 FFT on overlapping, Hann-windowed frames. Precompute all rotations
-- once so analysis costs no trigonometric calls in the sample loop.
local N = 256
local window, rev, c, s = {}, {}, {}, {}
for i = 0, N - 1 do
    local j, v = 0, i
    for _ = 1, 8 do
        j = j * 2 + v % 2
        v = math.floor(v / 2)
    end
    rev[i] = j
    window[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (N - 1))
    c[i], s[i] = math.cos(2 * math.pi * i / N), -math.sin(2 * math.pi * i / N)
end

--- Return a streaming spectral flux detector for one recording.
return function()
    local x, y, prev, ring = {}, {}, {}, {}
    local pos = 0
    local function sample(v)
        ring[pos] = v
        pos = (pos + 1) % N
    end
    local function flux()
        for i = 0, N - 1 do
            x[rev[i]], y[rev[i]] = (ring[(pos + i) % N] or 0) * window[i], 0
        end
        local size = 2
        while size <= N do
            for base = 0, N - 1, size do
                for j = 0, size / 2 - 1 do
                    local a, b, k = base + j, base + j + size / 2, j * N / size
                    local u, v = x[b] * c[k] - y[b] * s[k], x[b] * s[k] + y[b] * c[k]
                    x[b], y[b] = x[a] - u, y[a] - v
                    x[a], y[a] = x[a] + u, y[a] + v
                end
            end
            size = size * 2
        end
        local rise = 0
        for i = 1, N / 2 do
            local mag = math.sqrt(x[i] ^ 2 + y[i] ^ 2)
            rise = rise + math.max(0, mag - (prev[i] or 0))
            prev[i] = mag
        end
        return rise / N
    end
    return sample, flux
end
