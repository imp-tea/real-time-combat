-- FireRed v0.4.20. Let the native bridge prepare its party and writeback
-- closure, then replace only the synchronous start of a supported encounter.
return function(mod)
  local function load(name,...)
    return assert(loadstring(assert(mod:read(name)), "@"..name))(...)
  end
  local data=load("data.lua",mod,load)
  local preparation=mod.exports.preparation
  mod.hooks:wrap("core.update",function(next,g,dt)
    if preparation.ready then return next(g,dt) end
    data.step()
  end)
  load("safari_overworld.lua","text",mod)
  -- Import only the two retired services and dialogue for field mechanics.
  local lines,Text,Space,retire=load("field_dialogue.lua")
  local stock={["0817e6f6"]=true,["0819214c"]=true,["0819f71f"]=true, -- party share
    ["0819f8e0"]=true,["081a3e87"]=true,["0819f217"]=true} -- flight, trades, fishing
  lines["0818d53b"]="It's a posted notice… Open KNOWN MOVES with M or LB to set your battle moves. Choose Options there to change your controls."
  mod.events:on("game.ready",function()
    local bundle=Space.ensureBundle(nil)
    retire(bundle)
    local text=bundle.text
    for address,line in pairs(lines) do
      local key="g3:"..address
      if not stock[address] and text[key] then text[key]=Text.fromAscii(line) end
    end
    text.gText_RestoreWhichMove=Text.fromAscii("Restore PP to which move?")
    local replace=Text.fromAscii("{STR_VAR_1} wants to learn\\n{STR_VAR_2}.\\pAll four PP move slots are full.\\nField moves use KNOWN MOVES.\\pReplace a PP move with\\n{STR_VAR_2}?")
    text.gText_PkmnNeedsToReplaceMove,text.gText_MonIsTryingToLearnMove=replace,replace
  end)
  local screen = "FieldRushBattle"
  local profile=load("profile.lua",mod,load)
  local engine, active, adapter, park
  local balance=load("balance.lua")
  mod.hooks:wrap("exp.gain",function(next,ctx)
    local amount=next(ctx)
    if active and ctx.battle and ctx.battle.fieldRush then return balance.experience(amount) end
    return amount
  end)
  local function visiting(game)
    local session=game.session
    return session and (session.map or ""):match("^FR_SAFARI_ZONE_") and
      require("src.core.game3.safari").isActive(session)
  end
  mod.hooks:wrap("movement.speed",function(next,frames,ctx)
    local speed=next(frames,ctx)
    if park then return park.speed(speed) end
    return speed
  end)
  mod.hooks:wrap("encounter.roll",function(next,pool,ctx)
    if park and mod.exports.wildlife and ctx.mapId==mod.exports.wildlife.map and visiting(mod.game) then return nil end
    return next(pool,ctx)
  end)
  local function runtime()
    engine=engine or load("field.lua",mod,load,profile,data)
    return engine
  end
  -- Events expose a public record. Match the individual back to its party
  -- entry so the notebook records each native TM, tutor and evolution.
  local function learned(event)
    local session=mod.game.session
    local mon=event.mon and (event.mon.native or event.mon)
    if not (session and mon and mon.personality) then return end
    for _,m in ipairs(session.party or {}) do
      if m.personality==mon.personality and (not mon.otId or m.otId==mon.otId) then
        runtime().book.record(session,m,event.fromSpeciesId)
        return
      end
    end
  end
  mod.events:on("pokemon.move_learned",learned)
  mod.events:on("pokemon.evolved",learned)
  mod.events:on("pokemon.level_up",learned)
  local function eligible(o,f)
    if not f or not o or not (o.wild or o.trainerId or f.trainerId) then return false end
    for _,k in ipairs({"link","multi","spectate","frontier","frontierFoeHalf","partner",
      "ghostBattle","battleTower","eReader","secretBase",
      "firstBattleKind","tutorialKind",
      "headless","autoFight","pokedude","facility","unionRoom"}) do
      if o[k] or f[k] then return false end
    end
    return true
  end
  assert(mod.content.screens:register(screen,{new=function(_,s) return s end}))
  assert(mod.content.screens:register("FieldRushMoves",{new=function(_,s) return s end}))
  mod.hooks:wrap("save.write",function(next,g)
    if active and active.session==g.session then return false end
    return next(g)
  end)
  for _,hook in ipairs({"input.key","input.gamepad"}) do
    mod.hooks:wrap(hook,function(next,g,e)
      if data.event(e) then return true end
      if active and active.game==g then
        if active.choosingReplacement then
          if engine.book.event(g,e) then return true end
          if e.phase=="pressed" and (e.key=="m" or e.button=="leftshoulder") then
            if engine.book.open(g,e.key~=nil,active) then return true end
          end
        elseif active.event(active,e) then return true end
      end
      if not active and adapter and g.session then
        if park and park.event(g,e) then return true end
        if engine and engine.book.event(g,e) then return true end
        if e.phase=="pressed" and (e.key=="m" or e.button=="leftshoulder") then
          if runtime().book.open(g,e.key~=nil) then return true end
        end
      end
      return next(g,e)
    end)
  end
  mod.hooks:wrap("render.hud",function(next,g,v)
    next(g,v)
    if not preparation.ready then return data.draw(v) end
    if park and not active and not mod.exports.book then park.hud(g,v) end
    if engine then engine.book.hud(g,v) end
    local s=active
    if s and s.game==g and not s.failed then
      local depth=love.graphics.getStackDepth()
      local ok,err=xpcall(function()s:drawHud(v)end,tostring)
      if not ok then
        while love.graphics.getStackDepth()>depth do love.graphics.pop() end
        s.failed=err
      end
    end
  end)
  local function install()
    if adapter then return end
    profile.install()
    load("training.lua",mod,runtime)
    local Safari=require("src.core.game3.safari")
    local enter=Safari.enter
    function Safari.enter(session,...)
      local result=enter(session,...)
      -- EnterSafariMode calls enter() without arguments. Reset every paid
      -- visit, including a second one after timing out in the same game.
      session=session or require("src.core.game3.runtime").getSession()
      if result and session and mod.game.session==session and mod.game.mods.exports.field_rush==mod.exports then
        session.safari.secondsLeft=480
        if session.modData then session.modData.fieldRushWildlife=nil end
      end
      return result
    end
    local bridge=require("src.core.game3.battle_bridge")
    local battle=require("src.core.game3.battle")
    -- The bridge drops the encounter method. Follow the original table
    -- through startWild without adding properties to shared encounter rows.
    local rolls=require("src.core.game3.encounters")
    local origins=setmetatable({},{__mode="k"})
    local step,fish=rolls.onStep,rolls.rollFishing
    function rolls.onStep(...)
      local enc,reason=step(...)
      if enc then origins[enc]="step" end
      return enc,reason
    end
    function rolls.rollFishing(id,rod,...)
      if mod.exports.wildlife and id==mod.exports.wildlife.map and visiting(mod.game) then return nil end
      local enc,reason=fish(id,rod,...)
      if enc then origins[enc]="rod"..tostring(rod or 0) end
      return enc,reason
    end
    local original=bridge.start
    local function start(owner,g,foe,opts)
      if not (g and g.mods and g.mods.exports and g.mods.exports.field_rush==mod.exports) then
        return original(owner,g,foe,opts)
      end
      if active and active.session==g.session then return nil,"field battle active" end
      if not eligible(opts,foe) or not g.session or battle.isActive() then
        return original(owner,g,foe,opts)
      end
      -- Retain the previous wrapper for other mods. If another mod defers
      -- the trainer start, this scoped replacement will already be removed
      -- when it resumes, and the native engine takes over.
      local method=origins[foe]
      origins[foe]=nil
      local args={}
      for k,v in pairs(opts) do args[k]=v end
      args.fade=false
      local native=battle.start
      local function claim(o)
        battle.start=native
        if o.session~=g.session or not eligible(o,o.foe) then return native(o) end
        -- Roamer completion reads the encounter row if there is no native
        -- battle state. Do not replace someone else's active result state.
        if o.twoOpponents and not (o.foeHalf and o.double and o.trainerIdB) then return native(o) end
        if o.roamer and battle.getState() then return native(o) end
        if o.foe.ghost and not (o.session.map or ""):find("POKEMON_TOWER") then return native(o) end
        local prepared,s=xpcall(function()
          return runtime().prepare(g,o,method,opts)
        end,tostring)
        if not prepared then mod.log:warn("Field preparation: "..tostring(s)) end
        if not prepared or not s then return native(o) end
        local pending=bridge._finish
        s.finish=function(result)
          if s.failed or not s.lastCamera then return s.complete(result) end
          local function landed()
            if result=="win" then return s.evolve(function()s.complete(result)end,true) end
            s.complete(result)
          end
          if s.returnedToField then return landed() end
          s.toField(landed,result)
        end
        s.complete=function(result)
          if active~=s then return end
          s:close();active,mod.exports.active=nil,nil
          g.stack:pop()
          if g.session==o.session and pending==bridge._finish then
            if s.roamer then s.writeRoamer(foe) end
            mod.exports.result=result
            o.onDone(result)
            if result=="no_safari_balls" and g.session==o.session then
              local safari=require("src.core.game3.safari")
              if safari.isActive(o.session) then safari.outOfBallsMidBattle(o.session,g) end
            end
          end
        end
        -- An update or drawing failure must not leave a suspended script.
        -- Drop the modal, then let the stock engine fight the remaining team.
        local tick=s.update
        s.update=function(self,dt)
          if active~=self then return end
          if g.session~=o.session or pending~=bridge._finish then
            s:close();active,mod.exports.active=nil,nil
            g.stack:pop()
            return
          end
          local ok,err=false,self.failed
          if not err then ok,err=xpcall(function()tick(self,dt)end,tostring) end
          if ok or active~=self then return end
          mod.log:warn("Field recovery: "..tostring(err))
          if self.caught then return self.complete("catch") end
          if not self.foes[self.enemy] then return self.complete("win") end
          s:close();active,mod.exports.active=nil,nil
          g.stack:pop()
          local rest={}
          for _,mon in ipairs(self.foes) do
            if mon.hp>0 then rest[#rest+1]=mon end
          end
          if #rest==1 then o.double=false end
          o.foeParty=rest
          if o.wild then o.foe=rest[1] end
          require("src.core.game3.runtime").defer(function()
            if g.session==o.session and pending==bridge._finish then native(o) end
          end)
        end
        s:attach()
        active=s
        mod.exports.active=s
        mod.exports.result=nil
        if not mod.ui.push(g,screen,s) then
          s:close();active,mod.exports.active=nil,nil
          return native(o)
        end
        return true
      end
      battle.start=claim
      local ok,a,b=pcall(original,owner,g,foe,args)
      if battle.start==claim then battle.start=native end
      if not ok then error(a,0) end
      return a,b
    end
    bridge.start=start
    adapter=start
  end
  mod.hooks:wrap("input.step",function(next,game,dt)
    next(game,dt)
    if game.session then
      if active and active.session~=game.session then active:close();active,mod.exports.active=nil,nil end
      install()
      if not park and visiting(game) then park=runtime().park() end
      if park then park.tick(game,dt,active or mod.exports.book) end
    end
  end)
end
