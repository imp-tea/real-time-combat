-- Exercise the same manifest and range parsers as a stamped release build.
local engine,dir=arg[1],arg[2]
package.path=engine.."/?.lua;"..engine.."/?/init.lua;"..package.path
for i=3,#arg do assert(loadfile(dir.."/"..arg[i])) end
local file=assert(io.open(dir.."/manifest.json","r"))
local raw=assert(require("src.link.Json").decode(file:read("*a")))
file:close()
local manifest=require("src.mods.Manifest").validate(raw,dir)
local semver=require("src.mods.Semver")
assert(semver.satisfies("0.4.20",manifest.game_version))
assert(not semver.satisfies("0.4.18",manifest.game_version))
assert(#manifest.required_imports==1 and manifest.required_imports[1].verify=="mod")
print("PASS engine manifest and Lua syntax",#arg-2)

-- Check the import path without a game dump. Only the index and requested
-- sections are read. Reject partial files, stale formats and damaged data.
local decode=dofile(dir.."/catalog_json.lua")
local record=decode('{"key":[-2,3.1e-4,false,true],"absent":null}')
assert(record.key[1]==-2 and record.key[2]==3.1e-4 and not record.key[3] and record.key[4])
assert(record.absent==nil)
assert(not pcall(decode,'return {}'))
assert(not pcall(decode,'[] trailing data'))
local digest=string.rep("a",64)
local index=require("src.link.Json").encode({{"library",2,digest},{"assets/body/001.png",1,digest}})
local bytes=("RTC1%08d"):format(#index)..index.."{}x"
local function open(source)
  local imports={}
  function imports:info() return {size=#source} end
  function imports:read(id,offset,count)
    assert(id=="combat" and count<=8*1024*1024)
    return source:sub(offset+1,offset+count)
  end
  return assert(loadfile(dir.."/data.lua"))(imports,decode,function(data,hash)
    return hash==digest and data=="{}"
  end)
end
local data=open(bytes)
assert(data:read("library")=="{}")
assert(not pcall(open,bytes:sub(1,-2)))
assert(not pcall(open,"RTC0"..bytes:sub(5)))
assert(not pcall(data.read,data,"assets/body/001.png"))
assert(not pcall(data.read,data,"../main.lua"))
print("PASS import bounds, format and damaged data")
