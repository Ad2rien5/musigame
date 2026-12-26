local sounds={}
local FX={}
local rhythm={clear=0.56,streak=0.45,perfectplus=0.63,fall=0.36,laser=0.55,pulse=0.36,rise=0.45,impact=0.46,boost=0.65,chime=0.55,
    shield=0.7,drive=0.65,arrival=0.6}
function FX.load()
    local names={"motor","graze","combo","menu","won","lost"}
    for name in pairs(rhythm) do names[#names+1]=name end
    for _,name in ipairs(names) do
        sounds[name]=love.audio.newSource("assets/fx-"..name..".ogg","static")
    end
end
function FX.motor(s)
    local motor=sounds.motor
    if (s.state~="music" and s.state~="tutorial") or s.rhythmVolume==0 or s.arena.beat.frozen then
        if motor:isPlaying() then motor:stop() end
        return
    end
    local speed=0.5*s.arena.beat.base+0.5*s.arena.speed
    motor:setPitch(0.48+speed*0.62)
    motor:setVolume(s.rhythmVolume/100*math.min(0.13,speed*0.07))
    if not motor:isPlaying() then motor:setLooping(true);motor:play() end
end

-- Small rhythmic answers follow the melody up and down. They are not tuned to its key.
function FX.tick(s,name,pitch,gain)
    local sound=sounds[name]
    if not sound or s.sfx<=0 then return end
    sound:stop()
    sound:setPitch(pitch)
    sound:setVolume(s.sfx/100*gain)
    sound:play()
end

function FX.play(s,name)
    if name=="perfect" and s.arena.cues.parry then return end
    if name=="perfect" and s.arena.verdict=="PERFECT" then name="perfectplus" end
    local pitch=({parry=1.42,freeze=0.62,resume=1.28})[name]
    name=({parry="chime",freeze="fall",resume="impact",dash="boost",perfect="chime",hit="shield"})[name] or name
    local sound=sounds[name]
    local speed=s.arena and s.arena.speed or 1
    local gain=rhythm[name]
    local volume=gain and s.rhythmVolume*gain or s.sfx
    if sound and volume>0 then
        sound:stop()
        sound:setPitch(pitch or math.max(0.8,math.min(1.25,1+(speed-1)*0.32)))
        sound:setVolume(volume/100*math.min(1,0.8+0.2*speed))
        sound:play()
    end
end
return FX
