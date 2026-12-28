-- Preserve the story move order. Inherited moves remain locked until their
-- earlier evolution actually learned them. Tutors use the target's own pose.
local db,rules,cache,fitter,recipe=...
local implemented,postgame=db.set(rules.implemented),db.set(rules.postgame)
local signatures={[201]="MOVE_HIDDEN_POWER",[225]="MOVE_PRESENT"}
local function sorted(t)
  local keys={}
  for k in pairs(t) do keys[#keys+1]=k end
  table.sort(keys)
  return keys
end
local function history(lib)
  for key,batch in pairs(rules.batches) do lib.moveCosts[key]=batch.cost end
  for dex,row in ipairs(db.species) do
    local learned={}
    for key,how in pairs(row.learned) do
      if (implemented[key:sub(6)] or signatures[dex]==key) and (dex>151 or not rules.cape[key]) then
        learned[key]=how
      end
    end
    lib.learnsetHistory[tostring(dex)]=learned
  end
end
local function moveList(lib,dex)
  local id=tostring(dex)
  local rows,extra={},{}
  for key,how in pairs(lib.learnsetHistory[id]) do
    rows[key]={level=how.level,machine=how.machine,direct=true}
  end
  if dex==63 then rows.MOVE_CONFUSION=rows.MOVE_CONFUSION or {level=0,machine=false} end
  local parent=db.parents[id]
  while parent do
    for _,key in ipairs(sorted(lib.learnsetHistory[tostring(parent)])) do
      if not rows[key] then
        rows[key]={level=0,machine=false,inherited=true,fromAncestor=true}
        extra[#extra+1]=key
      end
    end
    parent=db.parents[tostring(parent)]
  end
  if dex==235 then
    for key,n in pairs(db.sketch) do
      if implemented[key:sub(6)] then rows[key]={level=0,machine=false,sketch=n};extra[#extra+1]=key end
    end
  end
  if dex>151 then table.sort(extra) end
  for key in pairs(db.species[dex].teach) do
    local row=rows[key] or {level=0,machine=false,teachingOnly=true}
    if key=="MOVE_ROCK_SLIDE" or rules.tutorDonors[key] then row.tutor=true else row.machine=true end
    if key~="MOVE_ROCK_SLIDE" then row.inherited=nil end
    rows[key]=row
  end
  local order,seen={},{}
  local function add(key)
    if rows[key] and not seen[key] then seen[key]=true;order[#order+1]=key end
  end
  for _,action in ipairs(rules.starters[id] or {}) do add("MOVE_"..action) end
  for _,action in ipairs({"STRENGTH","ROCK_THROW","ROCK_TOMB","ROCK_SMASH"}) do add("MOVE_"..action) end
  for _,action in ipairs(rules.legacy) do add("MOVE_"..action) end
  for _,key in ipairs(sorted(rows)) do
    if not rows[key].inherited and not rows[key].sketch then add(key) end
  end
  for _,key in ipairs(extra) do add(key) end
  return rows,order
end
local function generate(lib,dex,body)
  local id=tostring(dex)
  local scale=(lib.scales[id] or lib.rescueScales[id]).reach
  local fit=fitter(body)
  local rows,order=moveList(lib,dex)
  local pool,moves={},{}
  for i,key in ipairs(order) do
    local row=rows[key]
    local r,clip=recipe(dex,body,key,row)
    fit(key,r,clip,scale)
    moves[r.id]=r
    pool[i]={key=r.id,level=row.level,machine=row.machine,tutor=row.tutor,
      inherited=row.inherited,sketch=row.sketch}
  end
  local preferred={}
  if rules.loadouts[id] then
    for _,action in ipairs(rules.loadouts[id]) do
      local name=string.format("%03d:MOVE_%s",dex,action)
      if moves[name] then preferred[#preferred+1]=name end
    end
  else
    for i,item in ipairs(pool) do preferred[i]=item.key end
    if not rules.starters[id] then
      local function rank(k)
        local level=rows[k:sub(5)].level
        return ((moves[k].adaptation.damage or 0)>0 and 0 or 1000)+(level>0 and level or 999)
      end
      table.sort(preferred,function(a,b)
        local x,y=rank(a),rank(b)
        return x<y or x==y and a<b
      end)
    end
  end
  return {moves=moves,pool=pool,preferred=preferred}
end
return function(lib,progress)
  history(lib)
  local effects,count={[187]=true},0
  for dex=1,251 do
    local id=tostring(dex)
    local body=lib.bodies[id]
    local result=cache.record("moves/"..id,function() return generate(lib,dex,body) end)
    lib.fieldMoves[id],lib.defaultFieldMoves[id]=result.pool,result.preferred
    local keep={[0]=true,[5]=true,[6]=true,[7]=true}
    for key,r in pairs(result.moves) do
      lib.moves[key]=r
      count=count+1
      keep[r.body_clip]=true
      if r.charge_body_clip then keep[r.charge_body_clip]=true end
      for _,fx in ipairs(r.required_effects) do effects[fx]=true end
    end
    if dex<=151 or postgame[dex] then
      local clips={}
      for i,c in ipairs(body.clips) do
        if keep[i-1] or keep[c.id] or c.id==body.wake_clip then clips[#clips+1]=c end
      end
      body.clips=clips
    end
    progress("Fitting attacks",dex,251)
  end
  assert(count==9716,"Incomplete combat moves ("..count..")")
  return sorted(effects)
end
