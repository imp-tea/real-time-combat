-- FireRed v0.4.18. Let the native bridge prepare its party and writeback
-- closure, then replace only the synchronous start of a supported encounter.
return function(mod)
  local function load(name,...)
    return assert(loadstring(assert(mod:read(name)), "@"..name))(...)
  end
  local screen = "FieldRushBattle"
  local profile=load("profile.lua",mod,load)
  local engine, active, adapter
  local function runtime()
    engine=engine or load("field.lua",mod,load,profile)
    return engine
  end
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
      if active and active.game==g and active.event(active,e) then return true end
      if not active and adapter and g.session then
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
    local bridge=require("src.core.game3.battle_bridge")
    local battle=require("src.core.game3.battle")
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
          return runtime().prepare(g,o)
        end,tostring)
        if not prepared then mod.log:warn("Field preparation: "..tostring(s)) end
        if not prepared or not s then return native(o) end
        local pending=bridge._finish
        s.finish=function(result)
          if s.failed or s.evolving or not s.camera then return s.complete(result) end
          s.cut={phase="toField",time=0,returnDuration=.36,result=result,
            origin={cameraX=s.camera.x,cameraY=s.camera.y}}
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
    end
  end)
end
