-- Every song paints its own stage. The colors and the skyline come from the mix
-- alone. Pink, amber and mint keep their meaning, so no stage ever uses them.
local P = {}
local exp, floor = math.exp, math.floor

--- Hue, saturation and value to three color parts.
function P.color(h, s, v)
    local i = floor(6 * h) % 6
    local f = 6 * h - floor(6 * h)
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local list = { { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } }
    return { list[i + 1][1], list[i + 1][2], list[i + 1][3] }
end

--- Where a value stands among the 32 measured songs, from 0 to 1.
local function place(x, mean, spread)
    return 1 / (1 + exp(-1.7 * (x - mean) / spread))
end

function P.of(plan)
    if plan.palette then
        return plan.palette
    end
    local z = plan.profile
    local sum = z.drums + z.bass + z.vocals + z.other + z.hat + 1e-6
    local layers = {
        { "city", (z.drums / sum - 0.166) / 0.053 },
        { "peaks", (z.bass / sum - 0.25) / 0.069 },
        { "aurora", (z.vocals / sum - 0.233) / 0.088 },
        { "spires", (z.other / sum - 0.308) / 0.089 },
    }
    table.sort(layers, function(a, b)
        return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
    end)
    -- Deep mixes are blue, bright ones violet. Songs led by melody turn green.
    local bright = place((z.vocals + 0.5 * z.other) / sum, 0.387, 0.086)
    local hue = 0.55 + 0.25 * bright
    if layers[1][1] == "spires" and layers[1][2] > 0.6 then
        hue = 0.3 + 0.06 * bright
    end
    -- The second color stays inside the same safe range.
    local other = hue < 0.4 and 0.56 or hue < 0.67 and hue + 0.13 or hue - 0.14
    plan.palette = {
        hue = hue,
        scenery = layers[1][1],
        second = layers[2][1],
        sky = P.color(hue, 0.75, 0.3),
        sun = P.color(other, 0.72, 0.85),
        line = P.color(hue, 0.6, 0.95),
        beam = P.color(other, 0.55, 1),
        beams = 3 + floor(4 * bright + 0.5),
    }
    return plan.palette
end
--- The room of a scene. A chorus trades both colors, shows the second skyline and
-- brings more light, so it is another place.
function P.room(plan, scene)
    local base = P.of(plan)
    if not scene or scene.style.name ~= "chorus" then
        return base
    end
    if not base.loud then
        base.loud = {
            hue = base.hue,
            scenery = base.second,
            second = base.scenery,
            sky = { 0.36 * base.beam[1], 0.36 * base.beam[2], 0.36 * base.beam[3] },
            sun = base.line,
            line = base.beam,
            beam = base.line,
            beams = base.beams + 3,
            back = true,
        }
    end
    return base.loud
end
return P
