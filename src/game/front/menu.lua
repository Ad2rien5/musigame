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
    for _,size in ipairs({14,16,19,24,36,52,74}) do fonts[size]=g.newFont(size) end
end

local function label(size,title,x,y,color,width,align)
    g.setFont(fonts[size])
    g.setColor(color or white)
    if width then g.printf(title,x,y,width,align or "center") else g.print(title,x,y) end
end
Menu.label=label

function Menu.clock(t)
    return string.format("%02d:%02d",math.floor(t/60),math.floor(t%60))
end

local function button(b,x,y,w,h,focus)
    local mx,my=love.mouse.getPosition()
    local hot=mx>=x and mx<=x+w and my>=y and my<=y+h
    local c=focus and bg or white
    g.setColor(focus and mint or hot and {0.23,0.21,0.39} or {0.105,0.11,0.21})
    g.rectangle("fill",x,y,w,h,9)
    if hot then g.setColor(white);g.rectangle("line",x,y,w,h,9) end
    label(19,b[2],x+20,y+12,c)
    label(14,b[3],x,y+15,focus and bg or dim,w-20,"right")
end

local function rows(s)
    if s.state=="settings" then
        local function flag(x) return x and "On" or "Off" end
        return {{"adaptive","Adaptive difficulty",flag(s.adaptive)},{"effects","Visual effects",flag(s.effects)},
            {"shake","Screen shake",flag(s.shake)},{"volume","Volume",s.volume.."%"},
            {"back","Back","ESC"}}
    elseif s.state=="paused" then
        return {{"resume","Resume","ESC"},{"retry","Restart","R"},{"back","Main menu","M"}}
    elseif s.state=="won" or s.state=="lost" then
        return {{"retry","Retry","R"},{"back","Main menu","ESC"}}
    end
    return {{"play","Play track","ENTER"},{"choose","Choose song","O"},
        {"difficulty","Difficulty",s.level},{"lab","AI Lab","P"},
        {"settings","Settings","S"},{"quit","Quit","Q"}}
end

local function layout(s)
    if s.state=="paused" then return 445,315,390 end
    if s.state=="won" or s.state=="lost" then return 445,470,390 end
    return 88,232,402
end

function Menu.hit(s,mx,my)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do
        local top=y+(i-1)*58
        if mx>=x and mx<=x+w and my>=top and my<=top+48 then return b[1] end
    end
    if s.state=="menu" and mx>=690 and mx<=1110 and my>=568 and my<=612 then return "demo" end
end

local function buttons(s)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do button(b,x,y+(i-1)*58,w,48,i==1) end
end

function Menu.draw(s)
    g.clear(bg)
    local t=s.effects and love.timer.getTime() or 0
    local track=s.track
    local levels=track.levels
    local index=math.floor(t*25)%#levels
    local power=levels[index+1]
    for j=1,4 do
        g.setColor(0.16,0.15,0.30)
        g.circle("line",900,279,55*j)
    end
    for i=1,160 do
        local a=i*math.pi/80
        local energy=levels[(i+index)%#levels]
        local r=152+24*math.sin(4*a+t)+36*energy
        g.setColor(0.53+0.38*math.cos(a),0.7-0.26*math.cos(a),1)
        g.line(900+r*math.cos(a),279+r*math.sin(a),900+(r+energy*28)*math.cos(a),279+(r+energy*28)*math.sin(a))
        g.circle("fill",900+r*math.cos(a),279+r*math.sin(a),2.6)
    end
    label(14,"R H Y T H M    /    S U R V I V A L",90,70,mint)
    label(74,s.state=="menu" and "Musigame" or "Settings",84,94)
    label(16,"Stay alive until the last beat.",90,193,dim)
    buttons(s)
    label(14,"T R A C K   L E N G T H",755,222,dim,290)
    label(52,Menu.clock(track.duration),755,245,mint,290)
    label(16,"BEST   "..s.record,755,318,white,290)
    g.setColor(0.33,0.96,0.85,0.15+power*0.4)
    g.circle("line",900,279,107+power*14)
    local title=track.name
    local _,lines=fonts[24]:getWrap(title,490)
    if #lines>1 then title=lines[1].."..." end
    label(24,title,630,521,white,540)
    if s.state=="menu" then
        label(16,track.id=="orbit" and "D    /    Switch to Neon Transit" or "D    /    Switch to Orbit Shift",690,579,violet,420)
    end
    label(16,"WASD or arrows    /    Shift to focus    /    Space to dash    /    Esc to pause",88,622,white)
    label(14,s.message or "Drop MP3, WAV or OGG here. Drop a JSON chart after selecting a track.",88,658,dim)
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
        local stats={{"PROGRESS",math.floor(100*a.time/s.track.duration).."%"},
            {"GRAZE",a.grazes},{"MAX COMBO",string.format("%.1fx",a.best)},{"HITS",#a.hits}}
        for i,v in ipairs(stats) do
            local x=230+(i-1)*205
            label(14,v[1],x,350,dim,205)
            label(24,tostring(v[2]),x,377,white,205)
        end
    end
    buttons(s)
end
return Menu
