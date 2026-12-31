-- What makes the picture easier on the eyes: softer flashes, and colors that stay apart
-- for people who see red and green alike.
local C = { flash = 1 }

function C.set(s)
    C.flash = s.flashes == false and 0.2 or 1
end

-- Hues in degrees, from and to. Danger turns red, warnings yellow and help blue. The
-- violet of the stage lies too close to that blue, so it also loses color and light.
C.hues = { { 344, 360 }, { 400, 415 }, { 526, 565 }, { 615, 625 }, { 704, 720 } }
C.pale, C.dark = 0.45, 0.8

local code = [[
float hue(float h) {
    if (h < %f) h += 360.0;
    %s
    return h;
}
vec4 effect(vec4 color, Image image, vec2 at, vec2 screen) {
    vec4 c = Texel(image, at) * color;
    float top = max(c.r, max(c.g, c.b));
    float low = min(c.r, min(c.g, c.b));
    float d = top - low;
    if (d < 0.004) return c;
    float h = top == c.r ? (c.g - c.b) / d : top == c.g ? 2.0 + (c.b - c.r) / d : 4.0 + (c.r - c.g) / d;
    h = 60.0 * h;
    if (h < 0.0) h += 360.0;
    float violet = smoothstep(225.0, 245.0, h) * (1.0 - smoothstep(285.0, 310.0, h));
    float s = d / top * mix(1.0, %f, violet);
    float v = top * mix(1.0, %f, violet);
    vec3 k = clamp(abs(mod(hue(h) / 60.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
    return vec4(v * mix(vec3(1.0), k, s), c.a);
}]]

--- The same in Lua, for the test and for nothing else.
function C.turn(h)
    h = h < C.hues[1][1] and h + 360 or h
    for i = 1, #C.hues - 1 do
        local a, b = C.hues[i], C.hues[i + 1]
        if h <= b[1] then
            return (a[2] + (b[2] - a[2]) * (h - a[1]) / (b[1] - a[1])) % 360
        end
    end
    return h % 360
end

local shader, canvas, broken
local function prepare(g)
    if not shader then
        local steps = {}
        for i = 1, #C.hues - 1 do
            local a, b = C.hues[i], C.hues[i + 1]
            steps[i] = string.format(
                "if (h <= %f) return mix(%f, %f, (h - %f) / %f);",
                b[1],
                a[2],
                b[2],
                a[1],
                b[1] - a[1]
            )
        end
        shader = g.newShader(string.format(code, C.hues[1][1], table.concat(steps, "\n    "), C.pale, C.dark))
    end
    local w, h = g.getDimensions()
    if not canvas or canvas:getWidth() ~= w or canvas:getHeight() ~= h then
        canvas = g.newCanvas(w, h)
    end
end

--- Draw the whole picture with other colors. Without shaders it stays as it is.
function C.draw(on, render)
    local g = love.graphics
    if on and not broken and not pcall(prepare, g) then
        broken = true
    end
    if not on or broken then
        return render()
    end
    g.setCanvas({ canvas, stencil = true })
    g.clear(0, 0, 0)
    render()
    g.setCanvas()
    g.push("all")
    g.reset()
    g.setBlendMode("replace", "premultiplied")
    g.setShader(shader)
    g.draw(canvas)
    g.pop()
end

return C
