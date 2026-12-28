-- Run with LuaJIT against an isolated test install and its generated trainers.
local profile=assert(arg[1],"Expected a FireRed test profile")
local dir=arg[2] or profile.."/mods/field_rush"
local function read(name)return dofile(dir.."/"..name)end
local lib=dofile("tests/library.lua")(dir,arg[3],arg[4])
local leaders=read("leaders.lua")
leaders.movesets=read("gym_movesets.lua")
leaders.lateParties=read("late_boss_parties.lua")
leaders.validate(lib)
local original=dofile(profile.."/firered/data/generated/gba/trainers.lua").trainers
local count,members,extra,total=0,0,0,0
local checked={}
for _,group in ipairs({leaders.movesets,leaders.lateParties}) do
  for id in pairs(group) do
    assert(not checked[id],"Ambiguous team "..id)
    checked[id]=true
    local t=assert(original[id])
    local rows=leaders.party(id,t.party)
    assert(rows[#rows]==t.party[#t.party],"changed ace "..id)
    local nextSlot=1
    for slot,m in ipairs(rows) do
      if m==t.party[nextSlot] then nextSlot=nextSlot+1 end
      -- These rosters contain only Kanto and Johto species, whose native
      -- species numbers already equal their national dex numbers.
      assert(m.species<=251)
      local kit=assert(leaders.moves(lib,id,m.species,slot),id.." slot "..slot)
      assert(#kit>=1 and #kit<=8)
      total=total+#kit
    end
    assert(nextSlot==#t.party+1,"changed party order "..id)
    count,members,extra=count+1,members+#rows,extra+#rows-#t.party
    print(id,t.name,#rows)
  end
end
for id=410,420 do assert(checked[id]) end
print("PASS rosters",count,members,extra,total)
