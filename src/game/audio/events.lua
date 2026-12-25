local json = require("vendor.json")
local ai = require("ai.move_table")
local patterns = {ai=true,burst=true,spiral=true,laser=true,rain=true,
    tunnel=true,gate=true,wall=true,crossfire=true,ring=true}
local Events = {}
Events.__index = Events

local function within(n,lo,hi)
    return type(n) == "number" and n >= lo and n <= hi
end

function Events.new(list,duration)
    if type(list) == "string" then list = json.decode(list) end
    local meta = type(list)=="table" and list.events and list or {}
    list=meta.events or list
    assert(not meta.bpm or within(meta.bpm,1,400),"Invalid BPM")
    assert(not meta.boss or (meta.boss==true and duration>=35),"Boss needs 35 seconds")
    for _,field in ipairs({"tempos","sections"}) do
        local last=-1
        assert(type(meta[field] or {})=="table","Invalid timeline")
        for _,point in ipairs(meta[field] or {}) do
            assert(within(point.time,0,duration) and point.time>last,"Invalid timeline time")
            if field=="tempos" then
                assert(within(point.bpm,0,400),"Invalid local tempo")
            else
                assert(not point.speed or within(point.speed,.3,2.8),"Invalid section speed")
                assert(({intro=true,build=true,drop=true,breakdown=true,finale=true})[point.kind],"Invalid section")
            end
            last=point.time
        end
    end
    local beats=meta.beats or {}
    assert(type(beats)=="table","Invalid beats")
    local previous=-1
    for _,beat in ipairs(beats) do
        assert(within(beat,0,duration) and beat>previous,"Invalid beat")
        previous=beat
    end
    if meta.accents then
        assert(type(meta.accents)=="table" and #meta.accents==#beats,"One accent per beat required")
        for _,v in ipairs(meta.accents) do
            assert(type(v)=="table" and within(v.strength,0,1)
                and (v.band=="bass" or v.band=="mid" or v.band=="high"),"Invalid beat accent")
        end
    end
    assert(type(list) == "table" and #list > 0, "Empty chart")
    local last = 0
    for _,event in ipairs(list) do
        local p = event.parameters
        assert(within(event.time,last,duration), "Invalid event time")
        assert(ai[event.type] or event.type == "bass_explosion", "Unknown movement")
        assert(within(event.intensity,0,1), "Invalid intensity")
        assert(p and within(p.bullet_count,1,64) and p.bullet_count%1 == 0
            and within(p.speed,1,600), "Invalid wave parameters")
        assert(event.pattern == nil or patterns[event.pattern], "Invalid pattern")
        assert(within(event.duration or 4,0.1,30), "Invalid duration")
        assert(within(event.warning or 0.6,0,5), "Invalid warning")
        assert(within(event.direction or 0,-100,100), "Invalid direction")
        last = event.time
    end
    return setmetatable({list=list,accents=meta.accents,sync=meta.sync==true,tempos=meta.tempos,sections=meta.sections,index=1,duration=duration,bpm=meta.bpm,beats=beats,boss=meta.boss,director=meta.director==true},Events)
end

function Events:advance(seconds,fire)
    while self.list[self.index] and self.list[self.index].time <= seconds do
        fire(self.list[self.index])
        self.index = self.index+1
    end
end

return Events
