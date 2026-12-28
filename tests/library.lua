-- Private legacy reference for offline Kanto Rush comparisons. The player
-- ZIP has no RTC reader. tests/compare_import.py checks the new cache.
return function(dir, engine, path)
  package.path=(engine or ".local/engine").."/?.lua;"..package.path
  local file=assert(io.open(assert(path,"expected a developer combat.rtc"),"rb"))
  local decode=dofile(dir.."/catalog_json.lua")
  assert(file:read(4)=="RTC1")
  local index=decode(file:read(tonumber(file:read(8))))
  local lib,parts=nil,{}
  for _,row in ipairs(index) do
    if row[1]=="library" then
      lib=decode(file:read(row[2]))
    elseif tonumber(row[1]) then
      parts[tonumber(row[1])]=decode(file:read(row[2]))
    else file:seek("cur",row[2]) end
  end
  file:close()
  for i,part in ipairs(parts) do
    local dest=lib[lib.parts[i]]
    for k,v in pairs(part) do dest[k]=v end
  end
  return lib
end
