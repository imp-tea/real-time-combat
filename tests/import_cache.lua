-- ROM-free CI test. The engine integration test exercises real SHA-256, zlib
-- and PNGs. Here stable string identities stand in for the LÖVE data APIs.
local dir=assert(arg[1])
local files,ids={},{}
local serial=0
love={data={
  hash=function(_,s)
    if not ids[s] then
      serial=serial+1
      ids[s]=string.format("%064d",serial)
    end
    return ids[s]
  end,
  encode=function(_,_,s) return s end,
  compress=function(_,_,s) return s end,
  decompress=function(_,_,s) return s end
}}
local engine=assert(arg[2])
package.path=engine.."/?.lua;"..engine.."/?/init.lua;"..package.path
local GameVersion=require("src.core.GameVersion")
local Contract=require("src.import.CacheContract")
local marker
local function selectGame(id,index)
  GameVersion.set(id)
  local revision=GameVersion.revisions(id)[index].sha1
  marker=Contract.markerFor(id,revision)
  return revision
end
Contract.readMarker=function(version)
  assert(version==GameVersion.get())
  return marker
end
local source="first"
local mod={
  imports={info=function(_,id) assert(id=="pmd");return {md5=source} end},
  cache={
    read=function(_,path) return files[path] end,
    write=function(_,path,data) files[path]=data;return true end
  }
}
local rulesRevision=""
function mod:read(path)
  local file=assert(io.open(dir.."/"..path,"rb"))
  local data=file:read("*a")
  file:close()
  return data..(path=="rules.json" and rulesRevision or "")
end
local function open()
  return assert(loadfile(dir.."/import/cache.lua"))(mod,
    dofile(dir.."/catalog_json.lua"),dofile(dir.."/import/encode.lua"))
end
local function build(save)
  local image={encode=function() return {getString=function()return "sheet" end} end}
  save("assets/body/test.png",image)
  return {ticks={3,4},visible=true}
end
local function never() error("unexpected rebuild") end
assert(not pcall(open),"missing import marker")
marker="unknown"
assert(not pcall(open),"unsupported game revision")
local original=selectGame("firered",1)
local cache=open()
assert(cache.revision==original)
assert(not cache.previous)
assert(not pcall(cache.record,"sprites/test",function(save)
  build(save)
  error("interrupted before record commit")
end))
assert(not files["firered/sprites/test.dat"])
assert(cache.record("sprites/test",build).ticks[1]==3)
cache=open()
assert(not cache.previous and cache.record("sprites/test",never).visible)
cache.finish()
cache=open()
assert(cache.previous and cache.record("sprites/test",never).ticks[2]==4)
files["firered/assets/body/test.png"]="broken"
cache.record("sprites/test",build)
assert(cache.rebuilt==1 and cache.read("assets/body/test.png")=="sheet")
files["firered/sprites/test.dat"]="truncated"
cache.record("sprites/test",build)
assert(cache.rebuilt==2)
files["firered/sprites/other.dat"]=files["firered/sprites/test.dat"]
cache.record("sprites/other",build)
assert(cache.rebuilt==3)
cache.finish()
selectGame("ruby",1)
cache=open()
assert(not cache.previous)
cache.record("sprites/test",build)
cache.finish()
assert(files["ruby/sprites/test.dat"] and files["firered/sprites/test.dat"])
local revision=selectGame("ruby",2)
cache=open()
assert(not cache.previous and cache.revision==revision)
selectGame("firered",2)
assert(not open().previous)
selectGame("firered",1)
assert(open().previous)
source="second"
cache=open()
assert(not cache.previous)
cache.record("sprites/test",build)
assert(cache.rebuilt==1)
cache.finish()
rulesRevision="v2"
cache=open()
assert(not cache.previous)
cache.record("sprites/test",build)
assert(cache.rebuilt==1)
print("PASS resume, cache repair and source invalidation")
