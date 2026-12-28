-- Compare the move-to-species maps used by machines.lua against the
-- original installation for every teaching bit in FireRed's first 251 dexes.
local profile=assert(arg[1],"Expected a FireRed test profile")
package.path=assert(arg[2],"Expected an engine checkout").."/?.lua;"..package.path
local source=assert(arg[3],"Expected the generated Kanto Field Battles directory")
local function stock(name)return dofile(profile.."/firered/data/generated/gba/pokemon/"..name)end
local machines,tutors=stock("tmhm.lua"),stock("tutor.lua")
local function catalog(root,lib)
  local function read(name)return dofile(root.."/"..name)end
  local native=read("native_move.lua")
  if not lib then
    lib=read("library.lua")
    for _,part in ipairs(lib.parts) do
      for group,rows in pairs(read(part)) do
        for key,row in pairs(rows) do lib[group][key]=row end
      end
    end
  end
  local result={}
  for dex=1,251 do
    local all,teacher={},{}
    for _,row in ipairs(assert(lib.fieldMoves[tostring(dex)])) do
      local move=assert(lib.moves[row.key],row.key)
      if not move.rescueTechnique then
        local id=native(move)
        all[id]=row.key
        if row.tutor then teacher[id]=row.key end
      end
    end
    result[dex]={TM=all,HM=all,tutor=teacher}
  end
  return result
end
local original=catalog(source)
collectgarbage()
local dir=arg[4] or profile.."/mods/field_rush"
local packaged=catalog(dir,dofile("tests/library.lua")(dir,arg[2],arg[5]))
local function has(bits,j)return math.floor(bits/2^j)%2==1 end
local names=require("src.core.game3.constants.firered.moves").byId.MOVE_
local counts={TM=0,HM=0,tutor=0}
local matched={TM=0,HM=0,tutor=0}
local unsupported={}
local function check(kind,dex,id)
  local actual=packaged[dex][kind][id]
  assert(actual==original[dex][kind][id],kind.." mapping differs for "..dex.." "..names[id])
  counts[kind]=counts[kind]+1
  if actual then
    matched[kind]=matched[kind]+1
  else
    unsupported[id]=(unsupported[id] or 0)+1
    if names[id]~="MOVE_HIDDEN_POWER" then print("No field recipe in either library",kind,dex,names[id]) end
  end
end
for dex=1,251 do
  -- The extractor omits a species row if it has no compatible moves.
  local mask=machines.learnsets[dex] or {lo=0,hi=0}
  for index=0,57 do
    if has(index<32 and mask.lo or mask.hi,index%32) then
      check(index<50 and "TM" or "HM",dex,assert(machines.machines[index]))
    end
  end
  for index=0,14 do
    if has(tutors.learnsets[dex] or 0,index) then check("tutor",dex,assert(tutors.moves[index])) end
  end
  local cape=({[3]=338,[6]=307,[9]=308})[dex]
  if cape then check("tutor",dex,cape) end
end
for _,kind in ipairs({"TM","HM","tutor"}) do
  assert(counts[kind]>0)
  print("Supported in both libraries",kind,matched[kind],counts[kind])
end
for id,n in pairs(unsupported) do print("Unavailable in both libraries",names[id],n) end
print("PASS teaching")
