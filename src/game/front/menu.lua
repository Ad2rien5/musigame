local g = love.graphics
local Menu = {}
local fonts = {}
local buttons = {
    {"play","Play track","ENTER"}, {"choose","Choose song","O"},
    {"practice","Practice","P"}, {"quit","Quit","Q"}
}

function Menu.load()
    for _,size in ipairs({14,18,24,44,74}) do fonts[size] = g.newFont(size) end
end

local function label(size,text,x,y)
    g.setFont(fonts[size])
    g.print(text,x,y)
end

function Menu.hit(x,y)
    for i,b in ipairs(buttons) do
        local top = 306+(i-1)*67
        if x>=94 and x<=504 and y>=top and y<=top+54 then return b[1] end
    end
end

function Menu.draw(track,message)
    local time = love.timer.getTime()
    g.clear(0.035,0.043,0.095)
    for i=1,5 do
        g.setColor(0.18,0.23,0.4)
        g.circle("line",902,339,54*i)
    end
    for i=1,120 do
        local a = i*math.pi/60
        local r = 158+45*math.sin(5*a+time)+22*math.sin(11*a-time*2)
        g.setColor(0.52+0.38*math.cos(a),0.7-0.26*math.cos(a),1)
        g.circle("fill",902+r*math.cos(a),339+r*math.sin(a),5)
    end
    g.setColor(0.37,0.97,0.79)
    g.circle("fill",902,339,15+2*math.cos(time*4))
    label(14,"RHYTHM   /   SURVIVAL",96,84)
    g.setColor(1,1,1)
    label(74,"Musigame",90,108)
    label(18,"Dodge the waves until the music ends.",96,207)
    g.setColor(0.37,0.97,0.79)
    local title = track and track.name or "Neon Transit   /   Demo"
    g.setFont(fonts[18])
    if fonts[18]:getWidth(title)>415 then
        local _,lines = fonts[18]:getWrap(title,390)
        title = lines[1].."..."
    end
    label(18,title,96,260)
    local hover = Menu.hit(love.mouse.getPosition())
    for i,b in ipairs(buttons) do
        local top = 306+(i-1)*67
        local focus = hover==b[1] or (not hover and i==1)
        if focus then g.setColor(0.37,0.97,0.79) else g.setColor(0.11,0.14,0.24) end
        g.rectangle("fill",94,top,410,54,10)
        if focus then g.setColor(0.03,0.06,0.11) else g.setColor(1,1,1) end
        label(18,b[2],114,top+15)
        label(14,b[3],431,top+18)
    end
    g.setColor(0.76,0.8,0.94)
    label(18,"Arrow keys to move    /    Esc for menu",96,603)
    label(14,message or "Drop an MP3, WAV or OGG here. Drop a JSON chart after selecting a track.    D resets the demo.",96,644)
    g.setFont(fonts[14])
end

function Menu.result(won)
    g.setColor(0.03,0.04,0.09,0.88)
    g.rectangle("fill",0,0,1280,720)
    g.setColor(0.37,0.97,0.79)
    g.setFont(fonts[44])
    g.printf(won and "Track complete" or "Game over",0,310,1280,"center")
    g.setFont(fonts[18])
    g.setColor(1,1,1)
    g.printf("Enter to replay    /    Esc for menu",0,392,1280,"center")
    g.setFont(fonts[14])
end

return Menu
