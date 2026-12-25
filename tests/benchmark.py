"""Run a reproducible LÖVE simulation without changing the player's save."""

import argparse
import pathlib
import shutil
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--love", default="love")
parser.add_argument("songs", nargs="*", help="Optional genre=path values, e.g. Rock=track.mp3")
args = parser.parse_args()
songs = []
for item in args.songs:
    genre, sep, path = item.partition("=")
    if not sep or genre not in ("Rock", "Pop", "Rap", "EDM", "Metal", "Auto"):
        parser.error("Use genre=path for each track")
    songs.extend((genre, str(pathlib.Path(path).resolve(strict=True))))

with tempfile.TemporaryDirectory() as temp:
    game = pathlib.Path(temp) / "game"
    shutil.copytree(ROOT / "src/game", game)
    shutil.copytree(ROOT / "tests", game / "tests")
    (game / "main.lua").write_text("""
function love.errorhandler(message)
    print(debug.traceback(message))
    return function() return 1 end
end

function love.load(args)
    love.filesystem.setIdentity("musigame-benchmark")
    local Tracks=require("audio.tracks")
    local run=require("tests.bots")
    local function check(track,full)
        local c=track.events
        local counts,first={},0
        for _,x in ipairs({12,1588}) do
            for _,y in ipairs({12,888}) do
                local a=run(c,"corner",x,y,math.min(60,track.duration))
                counts[#counts+1]=#a.hits
                first=math.max(first,a.hits[1] or 60)
            end
        end
        local dodge=run(c,"dodge",800,450,math.min(60,track.duration))
        local random=run(c,"random",800,450,math.min(60,track.duration))
        print(track.name,#c.beats,table.concat(counts,","),dodge.time,random.time,first)
        if full then
            local a=require("arena").new(c,"Normal",true,true)
            a.invulnerable=999
            for i=1,math.floor(track.duration*10) do a:update(i*.1) end
            a:update(track.duration)
            print("complete",a.time,a.peakSpeed)
        end
        io.stdout:flush()
    end
    for i=1,#args,2 do check(Tracks.ready(Tracks.decode(args[i+1],nil,args[i])),true) end
    for _,entry in ipairs(Tracks.catalog()) do check(Tracks.demo(entry.id)) end
    love.event.quit()
end
""", encoding="utf-8")
    subprocess.run([args.love, str(game), *songs], check=True)
