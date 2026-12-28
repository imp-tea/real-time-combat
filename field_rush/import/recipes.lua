-- Resolve authored templates against move slots and species-specific PMD poses.
local db,rules=...
local fxKeys,behavior=db.set(rules.fxKeys),db.set(rules.behaviorKeys)
local contextual,roles=db.set(rules.contextual),db.set(rules.fxRoles)
local function available(id)
  if not id or id<0 or id>=448 then return false end
  local kind=db.uint(0xB9CC4+36*id)
  return kind>=1 and kind<=3
end
local function copy(source)
  local out={}
  for k,v in pairs(source) do out[k]=v end
  return out
end
local function list(set)
  local result={}
  for k in pairs(set) do result[#result+1]=k end
  table.sort(result)
  return result
end
local function effects(r)
  local used={}
  for _,section in ipairs({r.behavior,r.presentation,r.tuning}) do
    for k,id in pairs(section) do if roles[k] then used[id]=true end end
  end
  return used
end
local function put(r,scope,k,v)
  if v=="~delete" then v=nil end
  r[scope][k]=v
  r.adaptation[k]=v
end
local function patch(r,scope,values,replace)
  for k,v in pairs(values or {}) do
    if replace then r.tuning[k],r.presentation[k],r.behavior[k]=nil,nil,nil end
    put(r,scope,k,v)
  end
end
local function pacing(r,action)
  local t=r.adaptation
  local ranged=t.kind=="projectile" or t.kind=="beam" or t.kind=="strike" or t.kind=="ground"
    or t.kind=="electric" or t.kind=="area" and t.range>=40 or action=="WHIRLWIND"
  if ranged and t.revision~="fissure" then
    patch(r,"tuning",{cooldown=tonumber(string.format("%.3f",math.max(1.5,t.cooldown*1.5))),
      recovery=math.max(0.45,t.recovery),post_release_speed=0.6,finish_body=true})
  end
  if t.revision=="poison" or t.revision=="fast" then
    patch(r,"tuning",{recovery=0.1,post_release_speed=1.8,finish_body=false})
  end
  if t.kind=="melee" and not ranged or t.kind=="vines" then
    patch(r,"tuning",{tracking_commit=0.06,tracking_turn=540,
      approach_step=t.lunge_distance and t.lunge_distance~=0 and 0 or 6,approach_seconds=0.1})
    if t.kind=="melee" then patch(r,"tuning",{contact_half_angle=20,melee_active_seconds=0.15}) end
  end
end
local function release(clip,policy)
  local result={}
  for d,dir in ipairs(clip.directions) do
    local ticks,cue=0,nil
    for _,f in ipairs(dir.frames) do
      if not cue and bit.band(f.flags,2)~=0 then cue=ticks end
      ticks=ticks+f.duration_ticks
    end
    local half=math.floor(ticks/2)
    if ticks%2==1 and half%2==1 then half=half+1 end
    result[d]={ticks=policy and 10 or cue or half,basis=policy and "Authored windup for placeholder body policy"
      or cue and "native body flag 0x2" or "proposed midpoint"}
  end
  return result
end
local templates={}
for key,template in pairs(rules.templates) do
  local t=copy(template)
  for _,role in ipairs(rules.fxFields) do
    local id=t[role]
    if type(id)=="table" then
      local slots=db.moves[id.move].slots
      id=slots[id.slot] or slots[id.fallback]
    end
    if id and t.allow_fx_fallback and (not available(id) or contextual[id] or id>=227 and id<=235) then id=nil end
    t[role]=id
  end
  templates[key]=t
end

return function(dex,body,key,how)
  local action=key:sub(6)
  local info=db.moves[key]
  local canonical=({VACUUM_CUT="AIRCUTTER",WIDE_SLASH="SLASH"})[action]
  local r={id=string.format("%03d:%s",dex,key),name=info.name,native_move_id=info.id,
    category=assert(db.byName[canonical or action:gsub("_","")],key),move_type=info.type,
    behavior={},tuning={},presentation={},adaptation={species=dex}}
  if canonical then r.rescueTechnique=true;r.move_type=action=="VACUUM_CUT" and "FLYING" or "NORMAL" end
  local function selector(move)
    local data=db.moves[move]
    return data.exceptions[db.species[dex].index] or data.selector
  end
  local raw=selector(key)
  local template=templates[key=="MOVE_PRESENT" and "MOVE_HIDDEN_POWER" or key]
  local required={}
  if template then
    for k,v in pairs(template) do put(r,behavior[k] and "behavior" or fxKeys[k] and "presentation" or "tuning",k,v) end
    required[9],required[10]=true,true
    for _,role in ipairs(rules.fxFields) do
      if template[role] then required[template[role]]=true end
    end
  elseif key~="MOVE_ROCK_SLIDE" then
    for k,i in pairs({precast=0,release=2,impact=4}) do
      local id=info.slots[i]
      if available(id) then put(r,"presentation",k,id);required[id]=true end
    end
  end
  local t=r.adaptation
  local function special(n) return n==98 or n==99 or not body.clips[n+1] end
  local variant=t.release_variant or key=="MOVE_SOLARBEAM" and "MOVE_SOLARBEAM_2ND_TURN"
  local policy=t.body_policy
  if (dex>151 or how.fromAncestor) and not special(raw) then policy=nil end
  if special(raw) then policy=policy or "idle_cast" end
  if variant and not (how.fromAncestor and dex<=151) then
    r.charge_body_clip=body.clips[policy and 8 or raw+1].id
    raw=selector(variant)
    policy=special(raw) and "idle_cast" or nil
  end
  if key=="MOVE_ROCK_SLIDE" and dex>151 and how.tutor and not how.direct then raw,policy=1,nil end
  if how.teachingOnly and special(raw) then raw,policy=1,nil end
  put(r,"tuning","body_policy",policy)
  local clip=body.clips[policy and 8 or raw+1]
  if key=="MOVE_MUD_SLAP" then clip=body.clips[2] end
  r.body_clip=clip.id
  r.release_events=release(clip,policy and key~="MOVE_MUD_SLAP")
  if key=="MOVE_HIDDEN_POWER" then put(r,"presentation","projectile_art","stock_orb") end
  if key=="MOVE_PRESENT" then
    r.presentation={}
    patch(r,"presentation",{precast=22,projectile=142})
    patch(r,"tuning",{min_hit_stop=0.105,hit_stun=0.29,gift_stamina=18,gift_seconds=3})
    required={[22]=true,[142]=true}
  end
  local batch=rules.batches[key]
  if batch then
    for id in pairs(effects(r)) do required[id]=nil end
    for _,scope in ipairs({"behavior","tuning","presentation"}) do patch(r,scope,batch[scope],true) end
    for id in pairs(effects(r)) do required[id]=true end
    r.field_description=batch.description
  else
    r.field_description=assert(rules.descriptions[action],key)
  end
  local fx=rules.overrides.presentation[action] or {}
  local fields={"projectile","impact","stone_fx","debris_fx","beam","release"}
  for _,role in ipairs(fields) do
    if fx[role] and r.presentation[role] then required[r.presentation[role]]=nil end
  end
  for _,scope in ipairs({"tuning","behavior","presentation"}) do patch(r,scope,rules.overrides[scope][action]) end
  pacing(r,action)
  if batch then patch(r,"tuning",batch.assistance,true) end
  for _,role in ipairs(fields) do if r.presentation[role] then required[r.presentation[role]]=true end end
  r.required_effects=list(required)
  r.inherited_only=how.inherited
  r.trainer_sketch=how.sketch
  return r,clip
end
