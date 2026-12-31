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
local function frame(render)
    local g=love.graphics
    local x,y,k=Screen.transform()
    g.clear(0,0,0)
    g.push("all")
    g.setScissor(x,y,1280*k,720*k)
    g.translate(x,y)
    g.scale(k)
    render()
    g.pop()
end
--- One frame, letterboxed. `apart` turns the colors into ones that color-blind eyes tell apart.
function Screen.draw(render,apart)
    require("front.comfort").draw(apart,function() frame(render) end)
end
return Screen
