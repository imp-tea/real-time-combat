local mod,load=...
local kanto=require("src.core.game3.profile").active().family=="frlg"
local Passive=load("type_passives.lua")
local function identity(m)
  local ot=m.otId or 0
  local secret=ot>=65536 and math.floor(ot/65536) or m.otSecretId or 0
  return table.concat({ot%65536,secret%65536,m.personality or 0,m.species},"/")
end
local function passive(session,m)
  local key=identity(m)
  local data=session.modData and session.modData.field_rush
  local copy={species=m.species,personality=m.personality,otId=m.otId,otSecretId=m.otSecretId,
    kantoPassiveSpecies=m.species,kantoPassiveId=data and data.passives and data.passives[key]}
  return Passive.resolve(copy),key
end
-- The engine saves this extension table. No extra fields on party or PC records.
mod.exports.passiveFor=function(m)
  local ability=passive(mod.game.session,m)
  return ability and ability.id
end
mod.exports.setPassive=function(m,id)
  local session=mod.game.session
  if not session or not m.personality or mod.exports.active then return false end
  local allowed=false
  for _,v in ipairs(Passive.pool(m.species) or {}) do if v.id==id then allowed=true end end
  if not allowed then return false end
  session.modData=session.modData or {}
  local data=session.modData.field_rush or {passives={}}
  session.modData.field_rush=data
  data.passives=data.passives or {}
  data.passives[identity(m)]=id
  return true
end
if kanto then
  load("ability_capsule.lua")(mod,{
    resolve=function(m)return passive(mod.game.session,m)end,
    pool=Passive.pool,
  })
end
local function install()
  if not kanto then return end
  local Summary=require("src.ui.game3.summary_menu")
  local Data=require("src.core.game3.summary_data")
  local Chrome=require("src.ui.game3.bag_chrome")
  local ids=require("src.core.game3.constants.firered.items").byName
  local draw=Summary.draw
  local function current()
    local g=mod.game
    return g and g.session and g.mods and g.mods.exports.field_rush==mod.exports
  end
  local icon=Chrome.iconImage
  Chrome.iconImage=function(id)
    if current() and tonumber(id)==500 then return icon(ids.ITEM_X_SPECIAL) end
    return icon(id)
  end
  -- Project the field ability onto the summary only while the page paints.
  -- Keep party data, the PC record and the native ability lookup intact.
  Summary.draw=function()
    local party,index=Summary._party,Summary._cursor
    local m=party and party[index]
    if not current() or not m or Summary._nativeDelegate or not m.personality
      or require("src.core.game3.pokemon").isEgg(m) then return draw() end
    local p=passive(mod.game.session,m)
    if not p then return draw() end
    local view,copy={},{}
    for k,v in pairs(party) do view[k]=v end
    for k,v in pairs(m) do copy[k]=v end
    copy.abilityName,copy.ability=p.name,p.name
    view[index]=copy
    local previous=Data.abilityDescription
    Data.abilityDescription=function(id,name)
      if name==p.name then return p.description end
      return previous(id,name)
    end
    Summary._party=view
    local ok,result=pcall(draw)
    Summary._party,Data.abilityDescription=party,previous
    if not ok then error(result,0) end
    return result
  end
end
return {rules=Passive,passive=passive,install=install}
