local g=love.graphics
local Menu=require("front.menu")
local label=Menu.label
local mint,rose,amber,purple={0.33,0.96,0.85},{1,0.29,0.49},{1,0.71,0.28},{0.66,0.55,0.98}
local dim={0.67,0.71,0.83}
local View={}

local function background(t,levels,effects)
    local idx=math.floor(t*25)
    local v=effects and levels[idx%#levels+1] or 0
    g.setColor(0.036+0.093*v*v,0.043+0.025*(1-v),0.102+0.09*v)
    g.rectangle("fill",0,0,1280,720)
    if not effects then return end
    g.setColor(0.32,0.28,0.55,0.19)
    for x=0,1280,64 do g.line(x,0,x,720) end
    for y=0,720,64 do g.line(0,y+t*16%64,1280,y+t*16%64) end
    g.setColor(0.7,0.65,1,0.36)
    local stars={}
    for i=1,90 do
        stars[2*i-1],stars[2*i]=(i*179)%1280,(i*i*31+12*t)%720
    end
    g.points(stars)
    g.setColor(0.36,0.95,0.89,0.4)
    for i=1,36 do g.circle("fill",(i*137)%1280,(i*211+32*t)%720,1.3) end
    for i=0,59 do
        local h=levels[(i+idx)%#levels+1]*26
        g.setColor(0.33+0.67*v,0.96-0.65*v,0.9,0.46)
        g.rectangle("fill",0,i*12,h,5)
        g.rectangle("fill",1280-h,i*12,h,5)
    end

end

local function beam(w,width)
    if w.vertical then g.rectangle("fill",w.line-width/2,0,width,720)
    else g.rectangle("fill",0,w.line-width/2,1280,width) end
end

local function warning(w,time)
    g.setColor(amber)
    local kind=w.pattern
    if kind=="laser" then
        beam(w,2)
        g.setColor(1,0.7,0.2,0.22)
        beam(w,28)
    elseif kind=="wall" or kind=="crossfire" then
        for _,x in ipairs({10,1270}) do
            if kind=="crossfire" or (x==10)==w.vertical then
                g.line(x,0,x,w.gap-70)
                g.line(x,w.gap+70,x,720)
                g.setColor(mint)
                local sign=x==10 and 1 or -1
                for _,dy in ipairs({-62,62}) do
                    g.line(x,w.gap+dy,x+sign*64,w.gap+dy)
                end
                g.polygon("fill",x,w.gap-8,x,w.gap+8,x+sign*18,w.gap)
                g.setColor(amber)
            end
        end
    elseif kind=="rain" or kind=="ai" then
        for x=20,1280,48 do g.polygon("fill",x-5,6,x+5,6,x,14) end
        if kind=="ai" then g.rectangle("line",4,4,1272,712) end
    else
        g.circle("line",w.x,w.y,26+85*(w.start-time))
        g.circle("line",w.x,w.y,26)
        if kind=="spiral" then
            for i=0,2 do
                local angle=w.angle+2*math.pi*i/3
                g.line(w.x,w.y,w.x+80*math.cos(angle),w.y+80*math.sin(angle))
            end
        else
            g.setColor(mint)
            for _,a in ipairs({w.angle-0.38,w.angle+0.38}) do
                g.line(w.x,w.y,w.x+120*math.cos(a),w.y+120*math.sin(a))
            end
        end
    end
end

function View.player(p,inv)
    local x,y=p.x,p.y
    g.setColor(0.33,0.96,0.85,0.14)
    g.circle("fill",x,y,20)
    g.setColor(inv>0 and purple or mint)
    local u,v=p.facingX,p.facingY
    g.polygon("line",x+17*u,y+17*v,x-12*u-12*v,y-12*v+12*u,
        x-8*u,y-8*v,x-12*u+12*v,y-12*v-12*u)
    g.setColor(0.56,0.38,1,0.8)
    g.line(x-u*10,y-v*10,x-u*(p.dashing and 32 or 16),y-v*(p.dashing and 32 or 16))
    if inv>0 then g.circle("line",x,y,15+2*math.cos(20*inv)) end
    g.setColor(p.focus and {1,1,1} or mint)
    g.circle("fill",x,y,p.hitbox)
    if p.focus then g.circle("line",x,y,23) end
end

local function projectile(e,kind,age,effects)
    local x,y,r=e.x,e.y,e.size
    if effects then
        g.setColor(1,0.29,0.49,0.32)
        if e.vx*e.vx+e.vy*e.vy>900 then
            g.circle("fill",x-e.vx*0.05,y-e.vy*0.05,3,6)
        end
        if age<0.22 then g.circle("line",x,y,r+18*(1-age/0.22)) end
    end
    g.setColor(rose)
    if kind=="ai" then
        g.polygon("fill",x-r,y,x,y-r,x+r,y,x,y+r)
    elseif kind=="rain" or kind=="wall" or kind=="crossfire" then
        g.rectangle("fill",x-r*0.8,y-r*0.8,r*1.6,r*1.6,2)
    else
        g.circle("fill",x,y,r)
    end
    g.setColor(1,0.79,0.9)
    g.circle("fill",x,y,2)
end

local function shatter(x,y,t)
    for i=1,44 do
        local angle=i*2.4
        local radius=(110+i%7*34)*t
        g.setColor(0.45,0.94,1,math.max(0,1-t))
        g.circle("fill",x+radius*math.cos(angle),y+radius*math.sin(angle),2+i%4)
    end
end

local function boss(a,effects)
    local phase=a.phase
    local color=({intro=amber,spiral=purple,hunt=rose,final=amber,defeated=mint})[phase]
    if phase=="defeated" then
        if effects then shatter(640,162,2-a.remaining) end
        label(19,"CORE OFFLINE",0,130,color,1280)
        return
    end
    label(16,phase=="intro" and "WARNING   /   NOVA CORE" or
        "NOVA   /   "..phase:upper().."   /   "..math.ceil(a.remaining).."s",0,76,color,1280)
    local spin=effects and a.time or 0
    g.push("all")
    g.translate(640,162)
    for layer=1,3 do
        g.setColor(color)
        local r=layer*12+11
        g.rotate(spin*(layer==2 and -1.6 or 0.72))
        for i=1,6 do
            g.rotate(math.pi/3)
            g.line(-r*0.44,-r,r*0.44,-r)
            g.polygon("fill",0,-r-6,-4,-r+2,4,-r+2)
        end
    end
    g.circle("fill",0,0,13)
    g.setColor(1,1,1)
    g.circle("fill",0,0,5)
    g.pop()
end

function View.draw(s)
    local a=s.arena
    local p,t=a.player,a.time
    background(t,s.track.levels,s.effects)
    g.push("all")
    if s.shake and a.shake>0 then g.translate(24*a.shake*math.sin(111*t),22*a.shake*math.cos(94*t)) end
    if s.effects then
        g.setColor(0.64,0.52,1,0.22*a.pulse)
        g.circle("line",640,360,450-310*a.pulse)
        for _,v in ipairs(a.trail) do
            g.setColor(0.3,1,0.9,0.35*(1-v.age/v.life))
            g.circle("fill",v.x,v.y,8)
        end
    end
    if a.phase then boss(a,s.effects) end
    for _,w in ipairs(a.warnings) do warning(w,t) end
    for _,w in ipairs(a.groups) do
        if w.pattern=="laser" then
            g.setColor(rose); beam(w,14)
            g.setColor(1,0.8,0.9); beam(w,4)
        end
        if w.manager.movement=="obstacle_avoidance" then
            g.setColor(purple)
            for _,o in ipairs(w.manager.obstacles) do g.circle("line",o.x,o.y,o.radius) end
        end
        for _,e in ipairs(w.manager.enemys) do
            if t>=w.start+(e.delay or 0) then projectile(e,w.pattern,t-w.start-(e.delay or 0),s.effects) end
        end
    end
    if s.effects then
        for _,v in ipairs(a.sparks) do
            g.setColor(v.hit and rose or mint)
            for i=1,8 do g.circle("fill",v.x+120*v.age*math.cos(i*0.785),v.y+120*v.age*math.sin(i*0.785),2) end
            if v.bonus then label(14,"+"..v.bonus,v.x+12,v.y-30-65*v.age,mint) end
        end
    end
    if s.state=="dying" then shatter(p.x,p.y,s.death*2)
    else View.player(p,a.invulnerable) end
    if a.flash and t-a.flash<0.48 then
        if s.effects then
            g.setColor(0.33,1,0.84,1-(t-a.flash)*2)
            g.circle("line",p.x,p.y,25+135*(t-a.flash))
        end
        label(16,"PERFECT  +250",math.max(0,math.min(1080,p.x-100)),math.max(84,p.y-55),mint,200)
    end
    g.pop()
    for i=1,5 do
        g.setColor(i<=p.life/20 and mint or {0.24,0.23,0.35})
        g.rectangle("fill",24+i*30,26,24,9,3)
    end
    label(14,"DASH",54,44,dim)
    g.setColor(p.cooldown>0 and purple or mint)
    g.rectangle("fill",104,50,94*(1-p.cooldown/1.5),4)
    local _,lines=g.getFont():getWrap(s.track.name,420)
    label(16,lines[1],400,18,nil,480)
    label(14,Menu.clock(t).."    /    "..Menu.clock(s.track.duration),400,41,dim,480)
    label(24,string.format("%07d",math.floor(a.score)),970,14,nil,255,"right")
    label(14,string.format("%.1fx COMBO   /   %d GRAZE",a.combo,a.grazes),900,47,purple,325,"right")
    if s.debug then label(14,string.format("%s    %d FPS    density %.2f",a.mode,love.timer.getFPS(),a.scale),54,76,mint) end
    if s.debug and a.director then
        local d=a.director
        label(14,d.reason,54,99,mint)
        label(14,string.format("%.0f px/s   Edge %.0f%%   Centre %.0f%%",d.speed,100*(d.edge or 0),100*(d.center or 0)),54,120,dim)
    end
    if a.beats[a.beatIndex] then
        local i=a.beatIndex
        while a.beats[i] and a.beats[i]<t-0.121 do i=i+1 end
        for j=i,i+3 do
            if a.beats[j] then
                local delta=a.beats[j]-t
                if delta<1 then
                    g.setColor(math.abs(delta)<=0.12 and mint or purple)
                    g.circle("fill",640+delta*135,683,4)
                    g.circle("fill",640-delta*135,683,4)
                end
            end
        end
        g.setColor(mint)
        g.circle("line",640,683,9)
    end
    if s.track.id=="orbit" and t<8 then
        label(16,t<3 and "WASD or arrows to move    /    Shift for precision" or "Space to dash through danger",0,615,mint,1280)
    end
    g.setColor(mint)
    g.rectangle("fill",0,715,1280*t/s.track.duration,5)
end
return View
