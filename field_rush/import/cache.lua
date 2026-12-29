-- Each record owns its sheets. Write those first, then publish the record.
-- An interruption or a bad checksum invalidates only that piece of the build.
local mod,decode,encode=...
local store=mod.cache
local function digest(bytes)
  return love.data.encode("string","hex",love.data.hash("sha256",bytes))
end
local info=assert(mod.imports:info("pmd"))
local GameVersion=require("src.core.GameVersion")
local Contract=require("src.import.CacheContract")
local versionId=GameVersion.get()
local prefix=versionId.."/"
-- Match the engine's completed import, including non-default ROM revisions.
-- Only FireRed 1.0 can use the original script addresses in main.lua.
local marker=Contract.readMarker(versionId)
local revision
for _,candidate in ipairs(GameVersion.revisions(versionId)) do
  if marker==Contract.markerFor(versionId,candidate.sha1) then
    revision=candidate.sha1
    break
  end
end
local inputs={"rtc2",versionId,assert(revision,"Missing game ROM identity"),assert(info.md5)}
for _,file in ipairs({"rules.json","catalog_json.lua","import/encode.lua","import/rom.lua","import/shiny.lua","import/bodies.lua",
  "portrait_pixels.lua","import/compile_moves.lua","import/recipes.lua","import/fitting.lua","import/effects.lua","import/variants.lua"}) do
  inputs[#inputs+1]=digest(assert(mod:read(file)))
end
local version=digest(table.concat(inputs,"/"))
local cache={rebuilt=0,reused=0,revision=revision}
local function write(name,bytes)
  local ok,err=store:write(prefix..name,bytes)
  assert(ok,err or "Could not save combat data. Check free disk space.")
end
function cache.read(path)
  return assert(store:read(prefix..path),"Missing combat image. Restart to repair it.")
end
local function restore(path,stamp)
  local bytes=store:read(prefix..path)
  if not bytes or bytes:sub(1,64)~=digest(stamp..bytes:sub(65)) then return end
  local record=decode(love.data.decompress("string","zlib",bytes:sub(65)))
  for file,hash in pairs(record.images) do
    local png=store:read(prefix..file)
    if not png or digest(png)~=hash then return end
  end
  return record.value
end
function cache.record(name,generate)
  local path=name..".dat"
  local stamp=version.."/"..name
  local ok,result=pcall(restore,path,stamp)
  if ok and result then cache.reused=cache.reused+1; return result end
  local images={}
  local function save(file,image)
    local bytes=image:encode("png"):getString()
    write(file,bytes)
    images[file]=digest(bytes)
  end
  local value=generate(save)
  local raw=encode({value=value,images=images})
  assert(not raw:find("\\",1,true),"Unexpected escape in combat data")
  local bytes=love.data.compress("string","zlib",raw,1)
  write(path,digest(stamp..bytes)..bytes)
  cache.rebuilt=cache.rebuilt+1
  return value
end
function cache.finish()
  if not cache.previous then write("ready",version) end
end
cache.previous=store:read(prefix.."ready")==version
return cache
