local g=love.graphics
local Menu={}
local fonts={}
local mint={0.33,0.96,0.85}
local dim={0.64,0.68,0.82}
local white={0.96,0.97,1}
local violet={0.66,0.55,0.98}
local bg={0.043,0.043,0.102}
local pink={1,0.29,0.49}

function Menu.load()
    for _,size in ipairs({14,16,19,24,36,52,74}) do
        -- Rajdhani draws small for its point size. Other scripts fall back to the default face.
        fonts[size]=g.newFont("assets/font/Rajdhani-SemiBold.ttf",math.floor(size*1.2+0.5))
        fonts[size]:setFallbacks(g.newFont(size))
    end
    -- Letters are painted when they are first drawn, which would cost a picture during a run.
    local signs={}
    for i=32,126 do signs[#signs+1]=string.char(i) end
    local canvas=g.newCanvas(8,8)
    g.setCanvas(canvas)
    for _,font in pairs(fonts) do
        g.setFont(font)
        g.print(table.concat(signs).."·")
    end
    g.setCanvas()
    canvas:release()
end

local function label(size,title,x,y,color,width,align)
    g.setFont(fonts[size])
    g.setColor(color or white)
    y=y-size*0.18
    if width then g.printf(title,x,y,width,align or "center") else g.print(title,x,y) end
end
Menu.label=label

--- A star of a song: filled in its color, or only an outline while it is missing.
function Menu.star(x,y,r,color,glow)
    local tips={}
    for i=0,9 do
        local u,far=-math.pi/2+i*math.pi/5,i%2==0 and r or 0.44*r
        tips[2*i+1],tips[2*i+2]=x+far*math.cos(u),y+far*math.sin(u)
    end
    if color then
        if glow then
            g.setColor(color[1],color[2],color[3],0.18)
            g.circle("fill",x,y,1.45*r)
        end
        g.setColor(color)
        for _,t in ipairs(love.math.triangulate(tips)) do g.polygon("fill",t) end
    end
    g.setColor(color or {0.35,0.38,0.55})
    g.setLineWidth(1.5)
    g.polygon("line",tips)
end

function Menu.width(size,text) return fonts[size]:getWidth(text) end

--- Cut a text that is too long for its place, between two letters of any alphabet.
function Menu.fit(size,text,width)
    if fonts[size]:getWidth(text)<=width then return text end
    local utf8=require("utf8")
    if not utf8.len(text) then return "..." end
    for n=utf8.len(text)-1,1,-1 do
        local short=text:sub(1,utf8.offset(text,n+1)-1).."..."
        if fonts[size]:getWidth(short)<=width then return short end
    end
    return "..."
end

--- A small box, with a mark inside once a color is given.
function Menu.tick(x,y,color)
    g.setLineWidth(2)
    g.setColor(color or {0.35,0.38,0.55})
    g.circle("line",x,y,9)
    if color then g.line(x-4,y,x-1,y+4,x+5,y-4) end
    g.setLineWidth(1)
end

function Menu.clock(t)
    return string.format("%02d:%02d",math.floor(t/60),math.floor(t%60))
end

local function button(b,x,y,w,h,focus)
    local mx,my=require("front.screen").point(love.mouse.getPosition())
    local hot=mx>=x and mx<=x+w and my>=y and my<=y+h
    local c=focus and bg or white
    g.setColor(focus and mint or hot and {0.23,0.21,0.39} or {0.105,0.11,0.21})
    g.rectangle("fill",x,y,w,h,9)
    if hot then g.setColor(white);g.rectangle("line",x,y,w,h,9) end
    label(b[1]=="run" and 24 or 19,b[2],x+20,y+(b[1]=="run" and 8 or 12),c)
    label(14,b[3],x,y+15,focus and bg or dim,w-20,"right")
end

-- The screens of the old arena game, which only its tests and the AI Lab still open.
local function rows(s)
    if s.state=="paused" then
        return {{"resume","Resume","ESC"},{"retry","Restart","R"},{"back","Main menu","M"}}
    end
    return {{"retry","Retry","R"},{"back","Main menu","ESC"}}
end

local function layout(s)
    return 445,s.state=="paused" and 315 or 470,390
end

function Menu.hit(s,mx,my)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do
        local top=y+(i-1)*58
        if mx>=x and mx<=x+w and my>=top and my<=top+48 then return b[1] end
    end
end

local function buttons(s)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do button(b,x,y+(i-1)*58,w,48,i==1) end
end

function Menu.practice(s)
    local p=s.practice
    g.setColor(bg);g.rectangle("fill",0,0,1280,720)
    label(36,"Practice    /    "..s.track.name,80,100,mint,1120)
    label(52,Menu.clock(p.from).."    -    "..Menu.clock(math.min(s.track.duration,p.from+p.length)),0,225,nil,1280)
    label(19,"Left / Right    Seek 5s       L    Loop "..p.length.."s",0,332,dim,1280)
    label(19,"S    "..(p.static and "Static speed" or "Music sync").."       I    "..(p.safe and "Invincible" or "Damage on"),0,388,violet,1280)
    label(19,"Enter    Start loop       Esc    Back       2    Inspector",0,525,mint,1280)
end

function Menu.overlay(s)
    g.setColor(0.025,0.024,0.07,0.91)
    g.rectangle("fill",0,0,1280,720)
    if s.state=="paused" then
        label(52,"Paused",0,210,mint,1280)
    else
        local a=s.arena
        label(19,s.state=="won" and "TRACK COMPLETE" or "GAME OVER",0,90,mint,1280)
        label(74,a.rank,0,122,violet,1280)
        label(36,string.format("%07d",a.score),0,219,white,1280)
        label(16,(s.newBest and "NEW RECORD    /    " or "BEST    /    ")..s.record,0,274,mint,1280)
        if s.message then label(14,s.message,0,309,pink,1280) end
        local rate=a.blocks>0 and string.format("%.0f%%",100*a.perfect/a.blocks) or "-"
        local err=a.timed>0 and string.format("%.0f ms",1000*a.errorSum/a.timed) or "-"
        label(16,string.format("Rhythm   %s      /      Best streak   %d      /      Mean error   %s      /      Early   %d      Late   %d",rate,a.bestStreak,err,a.early,a.late),0,610,mint,1280)
        label(16,string.format("%s   /   Perfect   %d   /   Near misses   %d   /   Cleared   %d   /   Peak speed   %.2fx",Menu.clock(a.time),a.perfectPlus,a.grazes,a.cleared,a.peakSpeed),0,642,violet,1280)
        local stats={{"PROGRESS",math.floor(100*a.time/s.track.duration).."%"},
            {"ON BEAT",a.perfect},{"GRAZE",a.grazes},{"MAX COMBO",string.format("%.1fx",a.best)},{"HITS",#a.hits}}
        for i,v in ipairs(stats) do
            local x=140+(i-1)*200
            label(14,v[1],x,350,dim,205)
            label(24,tostring(v[2]),x,377,white,205)
        end
        g.setColor(0.2,0.2,0.35)
        g.rectangle("fill",235,436,810,4)
        g.setColor(mint)
        g.rectangle("fill",235,436,810*a.time/s.track.duration,4)
        g.setColor(pink)
        for _,t in ipairs(a.hits) do g.circle("fill",235+810*t/s.track.duration,438,6) end
    end
    buttons(s)
end

function Menu.credits()
    g.setColor(bg)
    g.rectangle("fill",0,0,1280,720)
    label(52,"Neon Concert",0,86,mint,1280)
    label(19,"Grieg   /   Mountain King   /   Czech National Symphony Orchestra, Musopen",0,194,white,1280)
    label(19,"Mozart   /   Turkish March   /   Romuald Greiss",0,232,white,1280)
    label(19,"Offenbach   /   Can Can   /   Musopen",0,270,white,1280)
    label(16,"Public domain recordings via Wikimedia Commons",0,307,dim,1280)
    label(19,"Cipher and The Complex   /   Kevin MacLeod (incompetech.com)",0,356,white,1280)
    label(16,"Converted to OGG, endings trimmed   /   https://creativecommons.org/licenses/by/4.0/",0,393,dim,1280)
    label(19,"Electronic cues generated with OpenAI Sound",0,452,violet,1280)
    label(14,"Pompeii / Josh Woodward    +    2012 / Kellee Maize    ·    CC BY 3.0    ·    converted to OGG",0,495,dim,1280)
    label(14,"Cloud Dancer + Monkeys Spinning Monkeys / Kevin MacLeod    ·    CC BY 4.0    ·    converted to OGG",0,521,dim,1280)
    label(14,"La Cucaracha / Pracchia-78 (public domain)    ·    The Entertainer / Gnissah (CC BY-SA 3.0)",0,547,dim,1280)
    label(16,"Esc   Back",0,620,mint,1280)
end
return Menu
