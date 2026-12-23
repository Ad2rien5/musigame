local sounds={}
local FX={}
function FX.load()
    for _,name in ipairs({"dash","perfect","graze","combo","hit","menu","won","lost"}) do
        sounds[name]=love.audio.newSource("assets/fx-"..name..".ogg","static")
    end
end
function FX.play(s,name)
    local sound=sounds[name]
    if sound and s.sfx>0 then
        sound:stop()
        sound:setVolume(s.sfx/100)
        sound:play()
    end
end
return FX
