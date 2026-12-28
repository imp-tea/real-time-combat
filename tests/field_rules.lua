-- Load the actual packed rule modules without opening any game save.
local dir=assert(arg[1],"Expected a Real Time Combat mod directory").."/"
local function read(name)return dofile(dir..name..".lua")end
local lib=read("library")
local names,types,records={},{},0
local function count(t)
  local n=0
  for _ in pairs(t)do n=n+1 end
  return n
end
for _,part in ipairs(lib.parts) do
  for k,row in pairs(dofile(dir..part).moves or {}) do
    assert(k==row.id and row.name and row.category and row.tuning,k)
    records=records+1
    names[row.name]=true
    types[row.move_type]=true
  end
end
types.NONE=nil -- Typeless techniques do not add another elemental family.
assert(count(types)==17 and records>=9700 and lib.tacticalAI==true)
assert(lib.moveCategories[337]=="physical") -- Dragon Claw uses the physical split.
print("Catalog",records,count(names),count(types))
-- Fixed base stats isolate the per-species bounds and training history.
package.loaded["src.core.game3.pokemon"]={stats=function(id)
  return ({[1]={hp=1,spe=1},[2]={hp=255,spe=255},[25]={hp=35,spe=90}})[id]
end}
local S=read("stamina")
local mon={species=25,level=100,metLevel=81}
local a={id=1,statuses={}}
S.bind({},a,mon)
assert(a.maxStamina==170 and a.stamina==170 and a.staminaRegen==14.4)
local b={id=2}
S.bind({},b,mon)
assert(b.maxStamina==165)
S.bind({trainerId=414},b,mon)
assert(b.maxStamina==190)
local function close(actual,expected) assert(math.abs(actual-expected)<1e-7,actual) end
assert(S.spend(a,30) and not S.spend(a,150))
S.recover(a,.8,false)
close(a.stamina,140)
S.recover(a,.7,false)
close(a.stamina,147.2)
a.statuses.numb={}
S.recover(a,1,true)
close(a.stamina,151.2)
a.statuses.numb=nil
a.statuses.recovery_lock={remaining=.5}
S.recover(a,.75,false,1.05)
close(a.stamina,154.98)
mon.species=2
S.refresh(a,mon)
assert(a.maxStamina==194 and a.staminaRegen==15)
close(a.stamina,178.98)
mon.species=1
S.refresh(a,mon)
assert(a.maxStamina==169 and a.staminaRegen==13)
close(a.stamina,153.98)
local clock=read("battle_clock").new()
clock:set("knockout",.4)
clock:set("pause",0)
assert(clock:step(1)==0)
clock:set("pause",nil)
assert(clock:step(1)==.4)
clock:set("knockout",nil)
assert(clock:step(1)==1)
local impact=read("impact")
close(impact.duration(10,100),.06)
close(impact.duration(50,100),.18)
print("PASS rules")
