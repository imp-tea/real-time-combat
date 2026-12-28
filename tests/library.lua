-- Headless tests use the installed readers. The Python package test checks
-- section hashes independently, in place of LÖVE's love.data.hash.
return function(dir, engine, path)
  package.path=(engine or ".local/engine").."/?.lua;"..package.path
  local file=assert(io.open(path or (dir.."/baseroms/combat.rtc"),"rb"))
  local imports={}
  function imports:info()return {size=file:seek("end")} end
  function imports:read(_,offset,count)
    assert(count<=8*1024*1024 and file:seek("set",offset))
    return assert(file:read(count))
  end
  local decode=dofile(dir.."/catalog_json.lua")
  local data=assert(loadfile(dir.."/data.lua"))(imports,decode,function()return true end)
  local lib=data.library()
  file:close()
  return lib
end
