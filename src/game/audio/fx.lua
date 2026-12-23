local sounds={}
local FX={}
local rhythm={laser=0.55,pulse=0.36,rise=0.45,impact=0.46,boost=0.65,chime=0.55,
    shield=0.7,drive=0.65,arrival=0.6}
function FX.load()
    local names={"graze","combo","menu","won","lost"}
    for name in pairs(rhythm) do names[#names+1]=name end
    for _,name in ipairs(names) do
        sounds[name]=love.audio.newSource("assets/fx-"..name..".ogg","static")
    end
end
function FX.play(s,name)
    name=({dash="boost",perfect="chime",hit="shield"})[name] or name
    local sound=sounds[name]
    local speed=s.arena and s.arena.speed or 1
    local gain=rhythm[name]
    local volume=gain and s.rhythmVolume*gain or s.sfx
    if sound and volume>0 then
        sound:stop()
        sound:setPitch(math.max(0.8,math.min(1.25,1+(speed-1)*0.32)))
        sound:setVolume(volume/100*math.min(1,0.8+0.2*speed))
        sound:play()
    end
end
return FX
