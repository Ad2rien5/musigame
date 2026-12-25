local Tracks=require("audio.tracks")
local Profile=require("profile")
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
    {"Aklımı Kaçırırdım","Yüzyüzeyken Konuşuruz","Pop"}
}
local filters={"All","Favorites","Recent","Classical","Rock","Metal","EDM","Pop","Rap","Latin","Ragtime"}
function Library.refresh(s,step)
    local entries={}
    if not s.popular then
        for _,e in ipairs(Tracks.catalog()) do entries[#entries+1]=e end
    end
    do
        for _,v in ipairs(songs) do
            local id=v[2].." / "..v[1]
            if s.popular or s.links[id] then
                table.insert(entries,{localFile=true,id=id,name=v[1],artist=v[2],genre=v[3],path=s.links[id],
                    preview=({Believer=43,Thunderstruck=20,["Şımarık"]=39})[v[1]]})
            end
        end
    end
    repeat
        s.filter=((s.filter or 0)+step-1)%#filters+1
        s.filterName=filters[s.filter]
        s.catalog={}
        local recent={}
        for i,k in ipairs(s.recent) do recent[k]=i end
        for _,e in ipairs(entries) do
            if s.filter==1 or (s.filter==2 and s.favorites[e.id]) or (s.filter==3 and recent[e.id])
                or s.filterName==e.genre then table.insert(s.catalog,e) end
        end
        if s.filter==3 then table.sort(s.catalog,function(a,b) return recent[a.id]<recent[b.id] end) end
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
