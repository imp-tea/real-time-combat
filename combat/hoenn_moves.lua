-- Moves that need another fighter's move, the local tile or a future hit.
local Engine=require("src.core.game3.battle.engine")
local Bg=require("src.core.game3.battle.bg")
local Moves=require("src.core.game3.battle.moves")
local Pokemon=require("src.core.game3.pokemon")

local MAGIC_COAT_AFFECTED=4

return function(K,native,Terrain,ids)
  local S,B=K.sim,K.behaviors
  local H={}
  local function present(w,a)
    return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a
  end
  local function copy(t)
    local result={}
    for k,v in pairs(t) do result[k]=v end
    return result
  end
  -- Temporary keys keep the move suffix for damage, sound and effect hooks.
  -- The caller supplies its own legal pose. No donor clip IDs or sprite
  -- offsets can be used on a different species.
  local function alias(w,caller,source)
    local key=caller.id:sub(1,3).."@"..B.config(caller).revision..source.id:match("(:MOVE_.+)$")
    if w.borrowedRecipes[key] then return key end
    local r=copy(source)
    r.id,r._arena,r.sprite_fit=key,nil,nil
    r.body_clip,r.release_events,r.charge_body_clip=caller.body_clip,caller.release_events,nil
    for _,scope in ipairs({"behavior","tuning","presentation","adaptation"}) do
      local part=copy(source[scope])
      for _,field in ipairs({"body_speed","body_policy","body_stationary","precast"}) do
        part[field]=caller[scope][field]
      end
      if part.species then part.species=caller.adaptation.species end
      r[scope]=part
    end
    w.library.moves[key]=r
    w.borrowedRecipes[key]=true
    return key
  end

  -- Use the same per-species native ID index as the party loadout.
  local natureSources={}
  local function nature(id)
    local num=Engine.NATURE_POWER_MOVES[id] or 129
    if not natureSources[num] then
      for dex=1,386 do
        local key=ids[dex*1000+num]
        if key then natureSources[num]=key;break end
      end
    end
    return assert(natureSources[num],"Missing Nature Power move")
  end
  local function terrain(s,a)
    if not s.ground.layout and type(s.terrain)=="number" then return s.terrain end
    local tile=Terrain.sample(s,a)
    local map=s.game.data.maps[s.session.map]
    for _,p in ipairs(s.ground.tiles) do
      if tile.cellX>=p.ox and tile.cellX<p.ox+p.w and tile.cellY>=p.oy and tile.cellY<p.oy+p.h then
        map=p.def
        break
      end
    end
    local id
    local layout=s.ground.layout
    if layout then
      local T=Bg.TERRAIN
      id=tile.kind=="grass" and T.GRASS or tile.floor=="sand" and T.SAND
        or layout.theme=="underwater" and T.UNDERWATER
        or tile.kind=="water" and (layout.theme=="ocean" and T.WATER or T.POND)
        or layout.leader and T.BUILDING or layout.theme=="cave" and T.CAVE
        or layout.theme=="mountain" and T.MOUNTAIN
        or (layout.theme=="indoor" or layout.theme=="industrial") and T.BUILDING or T.PLAIN
    else id=Bg.resolveFromBehavior(tile.behavior,map.kind,map.mapType) end
    local cell=s.surfaces and s.surfaces:at(a.x,a.y)
    if cell then
      if cell.sand then return Bg.TERRAIN.SAND end
      if cell.grassTeam then return Bg.TERRAIN.GRASS end
      if cell.wet then return Bg.TERRAIN.POND end
    end
    return id
  end

  -- A field move needing its own held input or a second selection cannot
  -- be performed by the one-button Assist cast.
  local excluded={assist=true,sleep_talk=true,mirror=true,mega_kick=true,mega_punch=true,
    withdraw=true,transform=true,stock_spit=true,stock_heal=true,snore=true,flow_follow=true}
  local function eligible(r)
    if not r or r.borrowedFrom or r.labOnly then return false end
    local t=B.config(r)
    return not excluded[t.revision]
      and not Engine.isForbiddenToCopy(native(r),false)
  end
  local function attachCalls(s,slots)
    local w=s.world
    local equipped={}
    w.natureMove=function(a) return nature(terrain(s,a)) end
    w.assistOptions=function(a)
      local pool={}
      local own=a.team==1
      for slot,m in ipairs(own and s.party or s.foes) do
        local sameTrainer=own or not s.foeHalf or (a.groupSlot<=s.foeHalf)==(slot<=s.foeHalf)
        if sameTrainer and slot~=a.groupSlot and m.species and m.species~=0 and not Pokemon.isEgg(m) then
          if own and not equipped[m] then equipped[m]=slots(s.session,m) end
          local kit=own and equipped[m] or s.kits[m]
          for i=1,4 do
            local key=kit and kit[i]
            local r=w.library.moves[key]
            if eligible(r) then
              pool[#pool+1]=B.config(r).revision=="nature_power" and w.natureMove(a) or key
            end
          end
        end
      end
      return pool
    end
    local function missing(a,key)
      return B.config(w.library.moves[key]).revision=="assist" and #w.assistOptions(a)==0
    end
    local can,unavailable=w.canAttack,w.moveUnavailable
    w.canAttack=function(a,key,ownOnly)
      if missing(a,key) then
        if a.id==1 then s.notice,s.noticeUntil="No teammate move to call",s.age+1.5 end
        return false
      end
      return not can or can(a,key,ownOnly)
    end
    w.moveUnavailable=function(a,key,ownOnly)
      if missing(a,key) then return "No teammate move to call" end
      if unavailable then return unavailable(a,key,ownOnly) end
    end
    w.calledMove=function(a,r)
      local rev=B.config(r).revision
      local key
      if rev=="assist" then
        local options=w.assistOptions(a)
        key=options[1+math.floor(B.random(w)*#options)]
      elseif rev=="nature_power" then key=w.natureMove(a)
      else return end
      return alias(w,r,w.library.moves[key])
    end
    local start=w.onAttackStarted
    w.onAttackStarted=function(a,c,r)
      if c.slotKey then
        -- Spend the call, not a previously banked charge or extra stamina.
        local rev=B.config(r).revision
        if rev=="hydro" then c.hydroPower=.5 elseif rev=="solar" then c.solarPower=.5 end
      end
      if start then start(a,c,r) end
    end
  end

  local function reply(w,a,b,key)
    local dx,dy=S.normalize(b.x-a.x,b.y-a.y)
    local c={id=w.nextAttack,key=key,dx=dx,dy=dy,facing=S.facing(dx,dy,a.facing),
      age=0,release=0,released=true,hit={}}
    w.nextAttack=w.nextAttack+1
    return c
  end
  function H.attach(s,slots)
    local w=s.world
    attachCalls(s,slots)
    local after=w.afterHit
    w.afterHit=function(a,b,r,c,damage,shot)
      local stance=b.statuses.bide
      if stance and damage>0 and S.hostile(a,b) then
        stance.lost=(stance.lost or 0)+damage
        stance.sourceActor=a
      end
      if after then after(a,b,r,c,damage,shot) end
    end
    w.releaseBide=function(a,stance)
      if not present(w,a) then return end
      local b=stance.sourceActor
      if not stance.lost or not present(w,b) then
        S.event(w,"miss",a,"Bide failed")
        return
      end
      local c=reply(w,a,b,stance.moveKey)
      c.reflectedHP,c.bideReply,c.counterReply=2*stance.lost,true,true
      S.event(w,"counter",a,"Bide")
      S.hit(w,a,b,w.library.moves[c.key],b.x+b.hurtX,b.y+b.hurtY,c)
    end
    w.coatable=function(r)
      return r.category=="status" and Engine.hasFlag(Moves.get(native(r)),MAGIC_COAT_AFFECTED)
    end
    w.reflectStatus=function(a,b,r,c,shot)
      if c.bounced then return false end
      if c.coated and c.coated[b] then return true end
      if not b.statuses.magic_coat or not S.hostile(a,b) or not w.coatable(r) then return false end
      b.statuses.magic_coat=nil
      c.coated=c.coated or {}
      c.coated[b]=true
      S.event(w,"counter",b,"Reflected "..r.name)
      if present(w,a) then
        local bounce=reply(w,b,a,c.key)
        bounce.bounced=true
        S.hit(w,b,a,r,a.x+a.hurtX,a.y+a.hurtY,bounce,shot,nil,nil,{confirmed=true})
      end
      return true
    end
  end
  function H.leave(a)
    a.statuses.bide,a.statuses.magic_coat=nil,nil
  end
  return H
end
