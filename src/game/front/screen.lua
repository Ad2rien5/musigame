local Screen={}
function Screen.transform()
    local w,h=love.graphics.getDimensions()
    local scale=math.min(w/1280,h/720)
    return (w-1280*scale)/2,(h-720*scale)/2,scale
end
function Screen.point(x,y)
    local ox,oy,scale=Screen.transform()
    return (x-ox)/scale,(y-oy)/scale
end
--- What the window shows, in the units of the 1280 x 720 picture: left, top, right, bottom.
function Screen.bounds()
    local x,y,k=Screen.transform()
    return -x/k,-y/k,1280+x/k,720+y/k
end
local function frame(render,wide)
    local g=love.graphics
    local x,y,k=Screen.transform()
    g.clear(0.02,0.022,0.06)
    g.push("all")
    if not wide then g.setScissor(x,y,1280*k,720*k) end
    g.translate(x,y)
    g.scale(k)
    render()
    g.pop()
end
--- One frame. `apart` turns the colors into ones that color-blind eyes tell apart. A `wide`
-- picture fills the whole window, the others stay inside their 16:9 frame.
function Screen.draw(render,apart,wide)
    require("front.comfort").draw(apart,function() frame(render,wide) end)
end
return Screen
