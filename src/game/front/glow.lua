local g = love.graphics
-- One bloom pass for the whole playfield. Bright colors are picked from the
-- finished picture at quarter size, so its cost never depends on shot count.
local G = {}
local pick, blur, full, small, swap, width, height, failed
local pickCode = [[
vec4 effect(vec4 color, Image image, vec2 at, vec2 screen) {
    vec3 c = Texel(image, at).rgb;
    float top = max(c.r, max(c.g, c.b));
    return vec4(c * smoothstep(0.55, 0.95, top), 1.0);
}]]
local blurCode = [[
extern vec2 step;
vec4 effect(vec4 color, Image image, vec2 at, vec2 screen) {
    vec3 c = Texel(image, at).rgb * 0.227;
    c += (Texel(image, at + step * 1.385).rgb + Texel(image, at - step * 1.385).rgb) * 0.316;
    c += (Texel(image, at + step * 3.231).rgb + Texel(image, at - step * 3.231).rgb) * 0.07;
    return vec4(c, 1.0);
}]]

local function prepare()
    local w, h = g.getDimensions()
    if w == width and h == height then
        return
    end
    for _, canvas in ipairs({ full, small, swap }) do
        canvas:release()
    end
    width, height = w, h
    full = g.newCanvas(w, h)
    small = g.newCanvas(math.ceil(w / 4), math.ceil(h / 4))
    swap = g.newCanvas(math.ceil(w / 4), math.ceil(h / 4))
    pick = pick or g.newShader(pickCode)
    blur = blur or g.newShader(blurCode)
end

--- Build canvases and shaders before the run, while nobody has to dodge.
function G.warm()
    pcall(prepare)
end

--- Draw with bloom. A driver without shaders or canvases draws it plainly.
function G.draw(enabled, strength, render)
    if enabled and not failed then
        local ok, reason = pcall(prepare)
        if not ok then
            failed = true
            print("Glow disabled: " .. tostring(reason))
        end
    end
    if not enabled or failed then
        return render()
    end
    local target = g.getCanvas()
    g.push("all")
    g.setCanvas({ full, stencil = true })
    g.push("all")
    g.setScissor()
    g.clear(0, 0, 0)
    g.pop()
    render()
    g.pop()
    g.push("all")
    g.origin()
    g.setScissor()
    g.setColor(1, 1, 1)
    g.setBlendMode("replace", "premultiplied")
    g.setCanvas(small)
    g.setShader(pick)
    g.draw(full, 0, 0, 0, small:getWidth() / width, small:getHeight() / height)
    g.setShader(blur)
    local w, h = small:getDimensions()
    for i = 1, 2 do
        blur:send("step", { i / w, 0 })
        g.setCanvas(swap)
        g.draw(small)
        blur:send("step", { 0, i / h })
        g.setCanvas(small)
        g.draw(swap)
    end
    g.setCanvas(target)
    g.setShader()
    g.draw(full)
    g.setBlendMode("add", "premultiplied")
    g.setColor(strength, strength, strength)
    g.draw(small, 0, 0, 0, width / w, height / h)
    g.pop()
end
return G
