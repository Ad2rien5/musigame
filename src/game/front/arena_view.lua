local g=love.graphics
local Menu=require("front.menu")
local label=Menu.label
local mint,rose,amber,purple={0.33,0.96,0.85},{1,0.29,0.49},{1,0.71,0.28},{0.66,0.55,0.98}
local dim={0.67,0.71,0.83}
local View={}

local function background(t,levels,effects,b,genre)
    local idx=math.floor(t*25)
    local v=effects and levels[idx%#levels+1] or 0
    local heat=effects and math.max(0,math.min(1,(b.base-0.65)/0.85)) or 0
    local warm=genre=="Rock" or genre=="Metal" or genre=="Latin"
    g.setColor(0.032+0.12*heat+0.04*v+(warm and 0.045 or 0),0.045+0.032*(1-heat),warm and 0.072 or 0.16-0.086*heat+0.04*v)
    g.rectangle("fill",0,0,1280,720)
    if not effects then return end
    local motion=b.motion or 0
    for i=0,5 do
        local x=90+220*i
        local foot=x+210*math.sin(motion*0.7+i)
        g.setColor(0.48+0.45*heat,0.35,1-0.58*heat,0.035+0.12*b.bands[2])
        g.polygon("fill",x,0,foot-105,720,foot+105,720)
    end
    g.setColor(0.35,0.59,1,0.16)
    for i=-12,12 do g.line(640+i*20,410,640+i*108,720) end
    for i=0,8 do
        local y=410+310*((i+motion%1)/9)^2
        g.line(0,y,1280,y)
    end
    local bass=b.pulse*(0.35+0.65*b.bands[1])
    local inset=3+9*bass
    g.setColor(0.55,0.65,1,0.15+0.4*bass)
    g.rectangle("line",inset,inset,1280-2*inset,720-2*inset,10)
    if b.dropSoon then
        local progress=math.min(1,b.untilNext*math.max(60,b.bpm)/120)
        g.setColor(1,0.73,0.34,0.82)
        for k=1,56 do
            local r=(120+(k*87)%620)*progress
            g.circle("fill",640+r*math.cos(k*2.4),360+r*math.sin(k*2.4),2)
        end
    end
    g.setColor(0.45,0.37,0.75,0.12+0.26*b.bands[1])
    if b.pulse>0 then g.circle("line",640,360,122+310*(1-b.pulse)) end
    g.setColor(0.24+0.7*heat,0.34,0.95-0.65*heat,0.14+0.30*b.bands[1])
    local gap=64+3*bass
    for i=-10,10 do
        local x=640+i*gap
        local y=360+i*gap+motion*16%64
        g.line(x,0,x,720)
        g.line(0,y,1280,y)
    end
    g.setColor(0.7,0.65,1,0.36)
    local stars={}
    for i=1,90 do
        stars[2*i-1],stars[2*i]=(i*179)%1280,(i*i*31+22*motion)%720
    end
    g.points(stars)
    g.setColor(0.36,0.95,0.89,0.4)
    for i=1,36 do g.circle("fill",(i*137)%1280,(i*211+54*motion)%720,1.3) end
    for i=0,59 do
        local h=b.bands[3-math.floor(i/20)]*(12+22*math.sin(math.pi*(i%20)/20))
        g.setColor(0.33+0.67*v,0.96-0.65*v,0.9,0.46)
        g.rectangle("fill",0,i*12,h,5)
        g.rectangle("fill",1280-h,i*12,h,5)
    end

end

local function beam(w,width)
    if w.vertical then g.rectangle("fill",w.line-width/2,0,width,900)
    else g.rectangle("fill",0,w.line-width/2,1600,width) end
end

local function warning(w,time)
    g.setColor(amber)
    if w.shots then
        for _,e in ipairs(w.shots) do
            g.setColor(purple)
            g.circle("line",e.x,e.y,e.size+5)
            if w.pattern=="sentinel" then
                local x=e.x+math.min(.8,w.start-time)*90*(w.id%2==0 and 1 or -1)
                g.polygon("fill",x-10,e.y,x,e.y-10,x+10,e.y,x,e.y+10)
            end
            g.setColor(amber)
            g.line(e.x,e.y,e.x+e.vx*.48,e.y+e.vy*.48)
            g.circle("fill",e.x,e.y,3+5*math.max(0,1-(w.start-time)/.8))
        end
        return
    end
    local kind=w.pattern
    if kind=="laser" then
        beam(w,2)
        g.setColor(1,0.7,0.2,0.22)
        beam(w,28)
    elseif kind=="wall" or kind=="crossfire" or kind=="gate" or kind=="tunnel" then
        for _,x in ipairs({10,1590}) do
            if kind=="crossfire" or (x==10)==w.vertical then
                g.line(x,0,x,w.gap-w.half)
                g.line(x,w.gap+w.half,x,900)
                g.setColor(mint)
                local sign=x==10 and 1 or -1
                for _,dy in ipairs({8-w.half,w.half-8}) do
                    g.line(x,w.gap+dy,x+sign*64,w.gap+dy)
                end
                g.polygon("fill",x,w.gap-8,x,w.gap+8,x+sign*18,w.gap)
                g.setColor(amber)
            end
        end
    elseif kind=="rain" or kind=="ai" then
        for x=20,1600,48 do g.polygon("fill",x-5,6,x+5,6,x,14) end
        if kind=="ai" then g.rectangle("line",4,4,1592,892) end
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
    g.setColor(mint)
    g.line(x+10*u,y+10*v,x-6*u-6*v,y-6*v+6*u,x-6*u+6*v,y-6*v-6*u,x+10*u,y+10*v)
    if p.focus then g.circle("line",x,y,23) end
end

local function projectile(e,kind,age,effects,speed,b)
    local x,y,r=e.x,e.y,e.size
    if effects then
        g.setColor(1,0.29,0.49,0.32)
        if e.vx*e.vx+e.vy*e.vy>900 then
            local tail=speed*0.085
            g.line(x,y,x-e.vx*tail,y-e.vy*tail)
            g.circle("fill",x-e.vx*tail*0.55,y-e.vy*tail*0.55,3,6)
        end
        if age<0.22 then g.circle("line",x,y,r+18*(1-age/0.22)) end
    end
    g.setColor(b.frozen and {0.64,0.85,1,0.68} or b.thawing and amber or rose)
    if kind=="ai" or kind=="hunter" or kind=="swarm" then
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
        if effects then shatter(800,202,2-a.remaining) end
        label(19,"CORE OFFLINE",0,130,color,1600)
        return
    end
    label(16,phase=="intro" and "WARNING   /   "..a.bossName or
        a.bossName.."   /   "..phase:upper().."   /   "..math.ceil(a.remaining).."s",0,76,color,1600)
    label(14,a.shield>0 and ("BOSS HP   "..a.shield) or "BOSS DOWN",880,145,mint)
    g.setColor(mint)
    g.rectangle("fill",880,168,a.shield,4,2)
    if a.broken and a.time-a.broken<1 then label(16,"+2500",880,183,mint) end
    local spin=effects and (a.beat.motion or 0) or 0
    g.push("all")
    g.translate(a.bossX or 800,202)
    for layer=1,3 do
        g.setColor(color)
        local r=layer*12+11+(effects and a.beat.pulse*layer*4 or 0)
        g.rotate(spin*(layer==2 and -1.6 or 0.72))
        if a.shield<100 and a.shield>0 then
            for _=1,math.floor((100-a.shield)/20) do
                g.line(r,0,r-7,4,r-12,-2,r-17,5)
                g.rotate(1.7)
            end
        end
        local sides=phase=='hunt' and 4 or phase=='final' and 8 or 6
        for _=1,sides do
            g.rotate(2*math.pi/sides)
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
    local b=a.beat
    background(t,s.track.levels,s.effects,b,s.track.genre)
    g.push("all")
    g.scale(0.8)
    if s.shake and a.shake>0 then g.translate(24*a.shake*math.sin(111*t),22*a.shake*math.cos(94*t)) end
    if s.effects then
        g.setColor(0.64,0.52,1,0.22*a.pulse)
        g.circle("line",800,450,450-310*a.pulse)
        for _,v in ipairs(a.trail) do
            g.setColor(0.3,1,0.9,0.35*(1-v.age/v.life))
            g.circle("fill",v.x,v.y,8)
        end
    end
    if b.frozen or b.thawing then
        g.setColor(0.15,0.47,0.87,0.23)
        g.rectangle("fill",0,0,1600,900)
        label(19,b.frozen and "HOLD   /   SAFE TO MOVE" or "RESUME",0,255,b.frozen and mint or amber,1600)
    elseif s.effects and a.resumed and t-a.resumed<0.6 then
        g.setColor(0.55,0.87,1,0.7-(t-a.resumed))
        g.circle("line",800,450,(t-a.resumed)*1150)
    end
    if a.zone then
        local z=a.zone
        g.setColor(z.spent and rose or amber)
        g.circle("line",z.x,z.y,z.radius)
        g.circle("line",z.x,z.y,z.radius*math.max(.02,math.min(1,(z.start-t)/.8)))
        g.setColor(1,.24,.14,z.spent and .42 or .12)
        g.circle("fill",z.x,z.y,z.radius)
        if not z.spent then
            label(16,"MOVE",math.max(0,math.min(1480,z.x-60)),math.max(96,math.min(770,z.y-48)),amber,120)
        end
    end
    if a.core then
        local c=a.core
        g.setColor(amber)
        g.circle("line",c.x,c.y,20+6*b.pulse)
        g.polygon("fill",c.x,c.y-14,c.x+10,c.y,c.x,c.y+14,c.x-10,c.y)
    end
    if a.phase then boss(a,s.effects) end
    for _,shot in ipairs(a.returns) do
        g.setColor(mint)
        g.circle("fill",shot.x,shot.y,6)
        g.circle("line",shot.x,shot.y,10)
    end
    for _,w in ipairs(a.warnings) do warning(w,t) end
    for _,w in ipairs(a.groups) do
        if (w.pattern=="gate" or w.pattern=="tunnel") and w.manager.enemys[1] then
            local x=w.manager.enemys[1].x
            local h=w.half+(w.bass and 65*b.bands[1] or 42*b.pulse)-9
            g.setColor(mint)
            for _,dy in ipairs({-h,h}) do
                local y=w.gap+(w.offset or 0)+dy
                g.line(x-18,y,x+18,y)
            end
        end
        if w.pattern=="laser" then
            g.setColor(b.frozen and dim or b.thawing and amber or rose); beam(w,14)
            g.setColor(1,0.8,0.9); beam(w,4)
        end
        if w.manager.movement=="obstacle_avoidance" then
            g.setColor(purple)
            for _,o in ipairs(w.manager.obstacles) do g.circle("line",o.x,o.y,o.radius) end
        end
        for _,e in ipairs(w.manager.enemys) do
            if t>=w.start+(e.delay or 0) then projectile(e,w.pattern,t-w.start-(e.delay or 0),s.effects,a.speed,b) end
        end
    end
    if s.effects then
        for _,v in ipairs(a.sparks) do
            g.setColor(v.hit and rose or mint)
            for i=1,8 do g.circle("fill",v.x+120*v.age*math.cos(i*0.785),v.y+120*v.age*math.sin(i*0.785),2) end
            if v.bonus then
                local f=math.min(1,v.age*3)
                g.circle("fill",v.x+(p.x-v.x)*f,v.y+(p.y-v.y)*f,4)
                label(14,"+"..v.bonus.."   NEAR MISS",v.x+12,v.y-30-65*v.age,mint)
            end
        end
    end
    if s.effects and ((a.nearUntil or 0)>t or a.combo>=3) then
        g.setColor(amber)
        g.circle("line",p.x,p.y,21)
    end
    if s.effects and b.eta<0.5 then
        g.setColor(b.eta<=0.13 and mint or purple)
        g.circle("line",p.x,p.y,19+b.eta*73)
    end
    g.setColor(p.cooldown<=0 and mint or dim)
    g.arc("line","open",p.x,p.y,16,-math.pi/2,-math.pi/2+math.pi*2*math.max(.01,1-p.cooldown/1.2))
    if s.state=="dying" then shatter(p.x,p.y,s.death*2)
    else View.player(p,a.invulnerable) end
    if a.flash and t-a.flash<0.48 then
        if s.effects then
            g.setColor(0.33,1,0.84,1-(t-a.flash)*2)
            g.circle("line",a.wave.x,a.wave.y,a.wave.radius*math.min(1,(t-a.flash)/0.22))
        end
        label(16,"COUNTER  +"..a.flashBonus,math.max(0,math.min(1400,p.x-100)),math.max(84,p.y-55),mint,200)
    end
    g.pop()
    g.setColor(0.14,0.15,0.26)
    g.rectangle("fill",49,21,154,19,6)
    for i=1,5 do
        g.setColor(i<=p.life/20 and (p.life<=20 and rose or mint) or {0.24,0.23,0.35})
        g.rectangle("fill",24+i*30,26,24,9,3)
    end
    if s.inspect or s.debug then
        label(14,string.format("%.0f BPM / %.2fx / %.0f%%",b.bpm,a.speed,100*(b.confidence or 0)),745,76,mint)
    end
    label(14,p.cooldown>0 and string.format("SPACE   %.1fs",p.cooldown) or "SPACE   DASH",540,641,mint,200)
    label(14,s.practice and (a.static and "J   STATIC" or "J   SYNC") or "SHIFT   FOCUS",54,44,dim)
    if a.feedback and t-a.feedback<0.44 then
        label(19,a.verdict,0,594,a.shieldCD>0.5 and amber or mint,1280)
    end
    if s.inspect then
        g.setColor(0.03,0.04,0.1,0.9);g.rectangle("fill",996,96,238,176,10)
        label(16,"RHYTHM   /   F2",1010,108,mint)
        for i,k in ipairs({"Kick","Bass","Mid","High"}) do
            label(14,k,1010,117+24*i,dim)
            g.setColor(purple)
            g.rectangle("fill",1075,122+24*i,140*(i==1 and b.pulse or b.bands[i-1]),6)
        end
        label(14,string.format("%s   /   Next %.2fs",b.section,b.eta),1010,239)
    end
    local _,lines=g.getFont():getWrap(s.track.name,420)
    label(16,lines[1],400,18,nil,480)
    g.setColor(mint)
    g.rectangle("fill",490,63,300*math.min(1,t/s.track.duration),3)
    label(14,Menu.clock(t).."    /    "..Menu.clock(s.track.duration),400,41,dim,480)
    label(24,string.format("%07d",math.floor(a.score)),970,14,nil,255,"right")
    label(14,string.format("%.1fx COMBO   /   %d GRAZE",a.combo,a.grazes),900,47,purple,325,"right")
    local section=b.section:upper()
    if b.nextSection and b.untilNext<=120/math.max(60,b.bpm) then section=b.nextSection:upper().." IN "..math.ceil(b.untilNext*math.max(60,b.bpm)/60)
    elseif b.nextSection then section=section.."  >  "..b.nextSection:upper() end
    label(14,section,54,677,b.dropSoon and amber or mint)
    label(14,"STREAK   "..a.streak,986,677,mint,238,"right")
    if s.debug then label(14,string.format("%s    %d FPS    density %.2f",a.mode,love.timer.getFPS(),a.scale),54,76,mint) end
    if s.debug and a.director then
        local d=a.director
        label(14,d.reason,54,99,mint)
        label(14,string.format("%.0f px/s   Edge %.0f%%   Centre %.0f%%",d.speed,100*(d.edge or 0),100*(d.center or 0)),54,120,dim)
    end
    if b.eta<math.huge then
        local span=math.max(1,(a.beats[b.index+4] or a.beats[#a.beats])-t)
        span=math.max(span,240/math.max(60,b.bpm))
        g.setColor(0.47,0.52,0.76,0.45)
        g.line(410,683,870,683)
        for j=b.index+1,b.index+4 do
            if a.beats[j] then
                local x=640+230*(a.beats[j]-t)/span
                g.setColor(a.beats[j]-t<=0.12 and mint or purple)
                g.circle("fill",x,683,5)
                g.circle("fill",1280-x,683,5)
            end
        end
        g.setColor(mint)
        g.circle("line",640,683,9+4*b.pulse)
    end
    if not s.practice and s.state=="music" and t<5 then
        label(16,t<3 and "WASD or arrows to move    /    Shift for precision" or "Space to dash through danger",0,615,mint,1280)
    end
    g.setColor(mint)
    g.rectangle("fill",0,715,1280*t/s.track.duration,5)
end
return View
