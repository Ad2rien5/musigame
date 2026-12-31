local Tracks=require("audio.tracks")
local Profile=require("profile")
local System=require("system")
local Library={}
local songs={
    {"Believer","Imagine Dragons","Rock"},{"Thunderstruck","AC/DC","Rock"},
    {"Numb","Linkin Park","Rock"},{"Smells Like Teen Spirit","Nirvana","Rock"},
    {"Blinding Lights","The Weeknd","Pop"},{"Bad Guy","Billie Eilish","Pop"},
    {"Lose Yourself","Eminem","Rap"},{"The Real Slim Shady","Eminem","Rap"},
    {"Animals","Martin Garrix","EDM"},{"Levels","Avicii","EDM"},
    {"Chop Suey!","System of a Down","Metal"},{"Gas Gas Gas","Manuel","EDM"},
    {"Şımarık","Tarkan","Pop"},{"Bir Derdim Var","Mor ve Ötesi","Rock"},
    {"Senden Daha Güzel","Duman","Rock"},{"Fark Var","Ceza","Rap"},
    {"Aklımı Kaçırırdım","Yüzyüzeyken Konuşuruz","Pop"},
    {"Billie Jean","Michael Jackson","Pop"},{"Beauty and a Beat","Justin Bieber ft. Nicki Minaj","EDM"},
    {"DtMF","Bad Bunny","Latin"},{"APT.","ROSÉ & Bruno Mars","Pop"},
    {"BIRDS OF A FEATHER","Billie Eilish","Pop"},{"Not Like Us","Kendrick Lamar","Rap"},
    {"Die With A Smile","Lady Gaga & Bruno Mars","Pop"},{"Golden","HUNTR/X","Pop"},
    {"End of Beginning","Djo","Pop"},{"Beautiful Things","Benson Boone","Pop"},
    {"Bohemian Rhapsody","Queen","Rock"},{"Rap God","Eminem","Rap"},
    {"Master of Puppets","Metallica","Metal"},{"Bangarang","Skrillex","EDM"},
    {"Time","Hans Zimmer","Classical"},{"Someone Like You","Adele","Pop"},
    {"One More Time","Daft Punk","EDM"},{"In the End","Linkin Park","Rock"},
    {"Alors on danse","Stromae","EDM"},{"Sandstorm","Darude","EDM"},
    {"Experience","Ludovico Einaudi","Classical"},{"Hadi Bakalım","Sezen Aksu","Pop"},
    {"Suspus","Ceza","Rap"},{"Dönence","Barış Manço","Rock"},
    {"Antidepresan","Mert Demir & Mabel Matiz","Pop"},{"Everyway That I Can","Sertab Erener","Pop"}
}
local filters={"All","My songs","Favorites","Recent","Classical","Rock","Metal","EDM","Pop","Rap","Latin","Ragtime"}
function Library.refresh(s,step)
    local entries={}
    if not s.popular then
        for _,e in ipairs(Tracks.catalog()) do entries[#entries+1]=e end
    end
    local seen={}
    local function add(id,name,artist,genre,path,digest)
        if not s.popular or type(path)~="string" or seen[path] then return end
        if not System.exists(path) then return end
        seen[path]=true
        local status="LOCAL AUDIO"
        if type(digest)=="string" and digest:match("^%x+$") then
            if love.filesystem.getInfo("mr-"..digest.."-htdemucs-1.json") then status="FOUR STEMS"
            elseif love.filesystem.getInfo("spectral-"..digest..".json") then status="SPECTRAL" end
        end
        entries[#entries+1]={localFile=true,id=id,name=name,artist=artist,genre=genre,path=path,status=status,audioId=digest}
    end
    local ok,rows=pcall(require("vendor.json").decode,love.filesystem.read("collection.json") or "[]")
    if ok and type(rows)=="table" then
        for _,row in ipairs(rows) do
            if type(row)=="table" and type(row.artist)=="string" and type(row.name)=="string" then
                add(row.artist.." / "..row.name,row.name,row.artist,row.genre,row.path,row.audioId)
            end
        end
    end
    for _,v in ipairs(songs) do
        local id=v[2].." / "..v[1]
        add(id,v[1],v[2],v[3],s.links[id])
    end
    for id,path in pairs(s.links) do
        if type(id)=="string" then add(id,id,"Local","Auto",path) end
    end
    -- The own songs come first, the bundled ones after them.
    if s.popular then
        for _,e in ipairs(Tracks.catalog()) do entries[#entries+1]=e end
    end
    require("music_run.campaign").order(s,entries)
    if #entries==0 then
        s.catalog,s.cursor,s.filterName={},1,"My music"
        return
    end
    repeat
        s.filter=((s.filter or 0)+step-1)%#filters+1
        s.filterName=filters[s.filter]
        s.catalog={}
        local recent={}
        for i,k in ipairs(s.recent) do recent[k]=i end
        for _,e in ipairs(entries) do
            if s.filter==1 or (s.filter==2 and e.localFile) or (s.filter==3 and s.favorites[e.id]) or (s.filter==4 and recent[e.id])
                or s.filterName==e.genre then table.insert(s.catalog,e) end
        end
        if s.filter==4 then table.sort(s.catalog,function(a,b) return recent[a.id]<recent[b.id] end) end
    until #s.catalog>0
    s.cursor=1
end
function Library.remember(s,id)
    if not id then return end
    for i=#s.recent,1,-1 do if s.recent[i]==id then table.remove(s.recent,i) end end
    table.insert(s.recent,1,id)
    s.recent[21]=nil
    Profile.save(s)
end
return Library
