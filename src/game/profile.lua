local json=require("vendor.json")
local Profile={}
local defaults={level="Normal",mode="easy",effects=true,shake=true,adaptive=true,director=true,habits=true,aiVersion=18,
    rhythmVolume=40,volume=70,sfx=50,delay=0,flashes=true,colors=false,fullscreen=false,taught=false,tutorialVersion=0}
local function read(path)
    local ok,value=pcall(json.decode,love.filesystem.read(path) or "{}")
    return ok and type(value)=="table" and value or {}
end

function Profile.load(s)
    local prefs=read("preferences.json")
    for _,field in ipairs({"favorites","recent","links","ranks"}) do
        s[field]=type(prefs[field])=="table" and prefs[field] or {}
    end
    for k,v in pairs(defaults) do
        s[k]=v
        if type(prefs[k])==type(v) then s[k]=prefs[k] end
    end
    -- Since version 18 the memory changes the fight, so it starts switched on once.
    if prefs.aiVersion~=defaults.aiVersion then s.habits,s.aiVersion=true,defaults.aiVersion end
    if not ({Easy=true,Normal=true,Hard=true,Expert=true})[s.level] then s.level="Normal" end
    if not require("music_run.balance").modes[s.mode] then s.mode=defaults.mode end
    for _,k in ipairs({"volume","sfx","rhythmVolume"}) do s[k]=math.min(100,math.max(0,s[k])) end
    -- How late the sound of these speakers or headphones is, in milliseconds.
    s.delay=math.min(350,math.max(0,s.delay))
    s.badges=type(prefs.badges)=="table" and prefs.badges or {}
    if s.level=='Expert' and not (s.badges.Normal or s.badges.Hard) then s.level='Hard' end
    s.records={}
    for k,v in pairs(read("scores.json")) do
        if type(k)=="string" and type(v)=="number" then s.records[k]=v end
    end
end

function Profile.save(s)
    local prefs={badges=s.badges,favorites=s.favorites,recent=s.recent,links=s.links,ranks=s.ranks}
    for k in pairs(defaults) do prefs[k]=s[k] end
    if not love.filesystem.write("preferences.json",json.encode(prefs)) then s.message="Settings not saved" end
end

local function key(s,track)
    track=track or s.track
    local chartId=track.wave and 'auto-v9-'..track.genre or track.chartId
    return table.concat({track.audioId,chartId,s.level},"|")
end

function Profile.best(s,track)
    return s.records[key(s,track)] or 0
end

function Profile.rank(s,entry) return s.ranks[key(s,entry)] or '-' end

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
    if won and (not s.ranks[key(s)] or a.score>s.record) then s.ranks[key(s)]=a.rank end
    Profile.save(s)
    s.newBest=a.score>s.record
    if s.newBest then
        s.records[key(s)]=a.score
        Profile.refresh(s)
        if not love.filesystem.write("scores.json",json.encode(s.records)) then s.message="Score not saved" end
    end
end
return Profile
