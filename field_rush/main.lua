-- FireRed v0.4.18. Let the native bridge prepare its party and writeback
-- closure, then replace only the synchronous start of a supported encounter.
return function(mod)
  local function load(name,...)
    return assert(loadstring(assert(mod:read(name)), "@"..name))(...)
  end
  local screen = "FieldRushBattle"
  local engine, active, adapter
  local function eligible(o,f)
    if not f or not o or not (o.wild or o.trainerId or f.trainerId) then return false end
    for _,k in ipairs({"link","multi","spectate","double","doubleBattle","twoOpponents","partner",
      "safari","roamer","ghost","ghostBattle","trainerTower","battleTower","eReader","secretBase",
      "firstBattle","firstBattleKind","oldManTutorial","tutorialKind","earlyRival","scriptedLoss",
      "noWhiteout","headless","autoFight","wildScripted","legendary","pokedude","facility","unionRoom"}) do
      if o[k] or f[k] then return false end
    end
    return true
  end
  assert(mod.content.screens:register(screen,{new=function(_,s) return s end}))
  mod.hooks:wrap("save.write",function(next,g)
    if active and active.session==g.session then return false end
    return next(g)
  end)
  local function install()
    if adapter then return end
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
        local ok,s=pcall(function()
          engine=engine or load("field.lua",mod,load)
          return engine.prepare(g,o)
        end)
        if not ok then mod.log:warn("Field preparation: "..tostring(s)) end
        if not ok or not s then return native(o) end
        local pending=bridge._finish
        s.finish=function(result)
          if active~=s then return end
          active,mod.exports.active=nil,nil
          g.stack:pop()
          if g.session==o.session and pending==bridge._finish then
            mod.exports.result=result
            o.onDone(result)
          end
        end
        -- An update or drawing failure must not leave a suspended script.
        -- Drop the modal, then let the stock engine fight the remaining team.
        local tick,draw=s.update,s.draw
        s.draw=function(self)
          if self.failed then return end
          local ok,err=pcall(draw,self)
          if not ok then self.failed=tostring(err) end
        end
        s.update=function(self,dt)
          if active~=self then return end
          if g.session~=o.session or pending~=bridge._finish then
            active,mod.exports.active=nil,nil
            g.stack:pop()
            return
          end
          local ok,err=false,self.failed
          if not err then ok,err=pcall(tick,self,dt) end
          if ok or active~=self then return end
          mod.log:warn("Field recovery: "..tostring(err))
          if self.caught then return self.finish("catch") end
          if not self.foes[self.enemy] then return self.finish("win") end
          active,mod.exports.active=nil,nil
          g.stack:pop()
          local rest={}
          for j=self.enemy,#self.foes do rest[#rest+1]=self.foes[j] end
          o.foeParty=rest
          if o.wild then o.foe=rest[1] end
          require("src.core.game3.runtime").defer(function()
            if g.session==o.session and pending==bridge._finish then native(o) end
          end)
        end
        active=s
        mod.exports.active=s
        mod.exports.result=nil
        if not mod.ui.push(g,screen,s) then
          active,mod.exports.active=nil,nil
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
      if active and active.session~=game.session then active,mod.exports.active=nil,nil end
      install()
    end
  end)
end
