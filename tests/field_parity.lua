-- Compare a local build to the original, trusted Kanto Rush installation.
-- The reference and FireRed profile never enter the public ZIP.
local dir,engine,path,profile,reference=unpack(arg)
assert(reference,"Expected extracted mod, engine, combat.rtc, FireRed profile and Kanto Rush library")
local lib=dofile("tests/library.lua")(dir,engine,path)
local function same(a,b,key)
  if a==b then return end
  if type(a)~="table" or type(b)~="table" then
    error(key.." differs ("..tostring(a).." vs "..tostring(b)..")")
  end
  for k,v in pairs(a) do same(v,b[k],key.."/"..k) end
  for k in pairs(b) do assert(a[k]~=nil,key.." missing "..k) end
end
local original=dofile(reference.."/library.lua")
local counts={}
for _,part in ipairs(original.parts) do
  for group,rows in pairs(dofile(reference.."/"..part)) do
    for key,value in pairs(rows) do
      same(lib[group][key],value,group.."/"..key)
      counts[group]=(counts[group] or 0)+1
    end
  end
end
for group,count in pairs(counts) do
  local n=0
  for _ in pairs(lib[group]) do n=n+1 end
  assert(n==count,group)
  print("Matched",group,count)
end
for key,value in pairs(original) do
  if not counts[key] and key~="parts" then same(lib[key],value,key) end
end
local scales=dofile(reference.."/kernel.lua")["data.species_scales"]
for species,scale in pairs(scales) do same(lib.scales[tostring(species)],scale,"scale/"..species) end

local anim=profile.."/firered/data/generated/gba/pokemon/battle_anims/pack.lua"
package.loaded["src.core.game3.battle.anim"]={preloadPack=function() return dofile(anim) end}
local native=dofile(dir.."/native_move.lua")
local profiles=assert(loadfile(dir.."/combat_audio_profiles.lua"))(lib,native)
same(profiles,dofile(reference.."/combat_audio_profiles.lua"),"audio")
print("PASS Kanto Rush library, scales and audio profiles")
