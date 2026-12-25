local json=require("vendor.json")
local Profile={}
local defaults={level="Normal",effects=true,shake=true,adaptive=true,director=true,
    rhythmVolume=40,volume=70,sfx=50,fullscreen=false,taught=false,tutorialVersion=0}
local function read(path)
    local ok,value=pcall(json.decode,love.filesystem.read(path) or "{}")
    return ok and type(value)=="table" and value or {}
end

function Profile.load(s)
    local prefs=read("preferences.json")
    for k,v in pairs(defaults) do
        s[k]=v
        if type(prefs[k])==type(v) then s[k]=prefs[k] end
    end
    if not ({Easy=true,Normal=true,Hard=true})[s.level] then s.level="Normal" end
    for _,k in ipairs({"volume","sfx","rhythmVolume"}) do s[k]=math.min(100,math.max(0,s[k])) end
    s.badges=type(prefs.badges)=="table" and prefs.badges or {}
    s.records={}
    for k,v in pairs(read("scores.json")) do
        if type(k)=="string" and type(v)=="number" then s.records[k]=v end
    end
end

function Profile.save(s)
    local prefs={badges=s.badges}
    for k in pairs(defaults) do prefs[k]=s[k] end
    if not love.filesystem.write("preferences.json",json.encode(prefs)) then s.message="Settings not saved" end
end

local function key(s,track)
    track=track or s.track
    return table.concat({track.audioId,track.chartId,s.level},"|")
end

function Profile.best(s,track)
    return s.records[key(s,track)] or 0
end

function Profile.refresh(s)
    s.record=s.records[key(s)] or 0
    s.legacy=s.records[s.track.name.."|"..tostring(s.track.duration).."|"..s.level]
end

function Profile.finish(s,won)
    local a,b=s.arena,s.badges
    if a.perfect>=10 then b.rhythm=true end
    if won then
        b[s.level]=true
        if #a.hits==0 then b.clean=true end
        b.master=b.Easy and b.Normal and b.Hard
    end
    Profile.save(s)
    s.newBest=a.score>s.record
    if s.newBest then
        s.records[key(s)]=a.score
        Profile.refresh(s)
        if not love.filesystem.write("scores.json",json.encode(s.records)) then s.message="Score not saved" end
    end
end
return Profile
