local g=love.graphics
local Menu={}
local fonts={}
local mint={0.33,0.96,0.85}
local dim={0.64,0.68,0.82}
local white={0.96,0.97,1}
local violet={0.66,0.55,0.98}
local bg={0.043,0.043,0.102}
local pink={1,0.29,0.49}
local gold={1,0.76,0.26}

function Menu.load()
    for _,size in ipairs({14,16,19,24,36,52,74}) do
        -- Rajdhani draws small for its point size. Other scripts fall back to the default face.
        fonts[size]=g.newFont("assets/font/Rajdhani-SemiBold.ttf",math.floor(size*1.2+0.5))
        fonts[size]:setFallbacks(g.newFont(size))
    end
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

local function rows(s)
    if s.state=="settings" then
        local function flag(x) return x and "On" or "Off" end
        return {{"adaptive","Adaptive difficulty",flag(s.adaptive)},{"effects","Visual effects",flag(s.effects)},
            {"shake","Screen shake",flag(s.shake)},{"volume","Music",s.volume.."%"},
            {"sfx","Sound effects",s.sfx.."%"},{"rhythmVolume","Rhythm FX   /   H",s.rhythmVolume.."%"},{"delay","Sound delay   /   B",s.delay.." ms"},{"director","AI Director",flag(s.director)},
            {"habits","AI learns your play   /   Off forgets",flag(s.habits)},
            {"fullscreen","Fullscreen   /   Ctrl+Enter",flag(s.fullscreen)},
            {"back","Back","ESC"}}
    elseif s.state=="paused" then
        return {{"resume","Resume","ESC"},{"retry","Restart","R"},{"back","Main menu","M"}}
    elseif s.state=="won" or s.state=="lost" then
        return {{"retry","Retry","R"},{"back","Main menu","ESC"}}
    end
    return {{"run","Play","ENTER"},{"mode","Mode   /   "..require("music_run.balance").modes[s.mode].name,"L"},{"popular","My music","H"},{"library","Campaign","B"},
        {"guide","Tutorial","T"},{"settings","Settings","S"},{"lab","AI Lab","P"}}
end

local function layout(s)
    if s.state=="paused" then return 445,315,390 end
    if s.state=="won" or s.state=="lost" then return 445,470,390 end
    if s.state=="settings" then return 88,152,402 end
    return 88,212,430
end

function Menu.hit(s,mx,my)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do
        local top=y+(i-1)*(({menu=60,settings=48})[s.state] or 58)
        if mx>=x and mx<=x+w and my>=top and my<=top+(s.state=="settings" and 43 or 48) then return b[1] end
    end
    if s.state=="menu" and mx>=780 and mx<=1020 and my>=345 and my<=390 then return "preview" end
    if s.state=="menu" and mx>=375 and mx<=518 and my>=642 and my<=672 then return "quit" end
    if s.state=="menu" and mx>=88 and mx<=360 and my>=642 and my<=672 then return "choose" end
    if s.state=="menu" and mx>=690 and mx<=1110 and my>=568 and my<=612 then return "demo" end
end

local function buttons(s)
    local x,y,w=layout(s)
    for i,b in ipairs(rows(s)) do button(b,x,y+(i-1)*(({menu=60,settings=48})[s.state] or 58),w,s.state=="settings" and 43 or 48,i==1) end
end

function Menu.draw(s)
    g.setColor(bg);g.rectangle("fill",0,0,1280,720)
    local t=s.effects and (s.preview and s.track.source:tell("seconds") or love.timer.getTime()) or 0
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
        local energy=levels[(i+index-1)%#levels+1]
        local r=152+24*math.sin(4*a+t)+36*energy
        g.setColor(0.53+0.38*math.cos(a),0.7-0.26*math.cos(a),1)
        g.line(900+r*math.cos(a),279+r*math.sin(a),900+(r+energy*28)*math.cos(a),279+(r+energy*28)*math.sin(a))
        g.circle("fill",900+r*math.cos(a),279+r*math.sin(a),2.6)
    end
    label(14,"M U S I G A M E    /    1 8",90,70,mint)
    label(s.state=="menu" and 74 or 52,s.state=="menu" and "Musigame" or "Settings",84,94)

    buttons(s)
    label(14,"R U N   T I M E",755,222,dim,290)
    local card=require("music_run.campaign").card(s,track)
    label(52,Menu.clock(card and card.length or track.duration),755,245,mint,290)
    label(16,card and (card.boss.."   /   "..card.difficulty.." of 5") or require("music_run.balance").lives.." LIVES",755,318,white,290)
    g.setColor(0.33,0.96,0.85,0.15+power*0.4)
    g.circle("line",900,279,107+power*14)
    if s.state=="menu" then
        label(16,"O    /    Open audio",90,647,mint)
        label(16,"Q    /    Quit",390,647,violet)
        label(14,s.preview and "M    /    Stop preview" or "M    /    Preview",780,350,mint,240)
        local pos=s.preview and s.track.source:tell("seconds")/track.duration or 0
        for i=0,119 do
            local h=2+levels[1+math.floor(i*#levels/120)]*13
            g.setColor(i/120<pos and mint or violet)
            g.rectangle("fill",720+3*i,483-h,2,h*2)
        end

    end
    local title=track.name
    local _,lines=fonts[24]:getWrap(title,490)
    if #lines>1 then title=lines[1].."..." end
    label(24,title,630,521,white,540)
    label(14,(track.tempo and track.tempo.." BPM" or track.events.bpm and track.events.bpm.." BPM" or "Free tempo").."     /     Adaptive Rhythm",640,556,dim,520)
    if s.state=="menu" then
        label(16,"D    /    Next track",690,585,violet,420)

    end
    label(14,"WASD    /    Move       ·       Amber warns       ·       Pink hits on the beat",560,621,dim,680)
    if s.state=="menu" or s.message then label(14,s.message or "Drop MP3, WAV or OGG here. Press T to learn the controls.",88,700-20*(s.state=="menu" and 1 or 0),dim) end
end

local function cardPosition(i)
    return 66+(i-1)%2*582,120+math.floor((i-1)/2)*128
end

function Menu.cardAt(mx,my)
    for i=1,8 do
        local x,y=cardPosition(i)
        if mx>=x and mx<=x+564 and my>=y and my<=y+114 then return i end
    end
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

function Menu.library(s)
    g.setColor(bg)
    g.rectangle("fill",0,0,1280,720)
    label(36,s.popular and "My music" or "Campaign",66,26)
    if #s.catalog==0 then
        label(24,"O   Open local music     /     Drop audio here     /     Esc   Back",0,330,mint,1280)
        return
    end
    label(16,"G   "..s.filterName.."      F   Favorite      "..s.cursor.." / "..#s.catalog,66,79,violet)
    label(16,(s.popular and "LOCAL FILES" or s.preview and "PREVIEW   15s" or "PREVIEW OFF"),710,54,mint,500,"right")
    local offset=math.floor((s.cursor-1)/8)*8
    for i=offset+1,math.min(#s.catalog,offset+8) do
        local entry=s.catalog[i]
        local x,y=cardPosition(i-offset)
        local selected=i==s.cursor
        local color=selected and mint or violet
        g.setColor(selected and {0.08,0.19,0.23} or {0.095,0.098,0.18})
        g.rectangle("fill",x,y,564,114,12)
        if selected then g.setColor(mint);g.rectangle("line",x,y,564,114,12) end
        label(19,(s.favorites[entry.id] and "* " or "")..entry.name,x+20,y+13,white)
        local card=entry.card
        local clear=entry.clear
        local stats=card and (card.boss.."   /   "..card.difficulty.." of 5") or ""
        for k,goal in ipairs({"done","broke","clean"}) do
            Menu.star(x+478+26*(k-1),y+56,10,clear and clear[goal] and gold or nil)
        end
        if entry.localFile then
            label(16,entry.artist.."   /   "..entry.genre,x+20,y+48,dim)
            label(14,entry.status.."   /   "..(card and Menu.clock(card.length).."   /   "..stats or "Enter to analyze"),x+20,y+80,color)
        else
        label(14,Menu.clock(card and card.length or entry.duration),x+430,y+16,color,112,"right")
        label(14,"CH "..entry.chapter.."    "..(entry.bossStage and "BOSS" or "LEVEL "..entry.number).."    /    "..stats,x+20,y+44,dim)

        local pos=selected and s.preview and s.preview:tell("seconds")/entry.duration or -1
        for j,v in ipairs(entry.wave) do
            local h=1+v*0.14
            g.setColor((j-1)/#entry.wave<pos and white or color)
            g.rectangle("fill",x+22+(j-1)*6,y+85-h,3,2*h,1)
        end
        end
    end
    label(16,s.popular and "Arrows   Browse      /      Enter   Play      /      O   Add file      /      Esc   Back" or "Arrows   Browse      /      M   Preview      /      Enter or click   Play      /      Esc   Back",0,656,dim,1280)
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

function Menu.prompt(s)
    g.setColor(bg);g.rectangle("fill",0,0,1280,720)
    if s.state=="loading" then
        label(36,"Analyzing track",0,298,mint,1280)
        g.setColor(dim);g.rectangle("line",390,375,500,8)
        g.setColor(mint);g.rectangle("fill",390,375,500*s.job.progress,8)
        label(16,s.track and "Esc to cancel" or "Preparing your first track",0,416,dim,1280)
        return
    end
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
    label(16,"Esc    /    Main menu",0,620,mint,1280)
end
return Menu
