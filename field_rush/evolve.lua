-- Keep the real FireRed scene, cancellation window and evolution event.
-- Only this battle's evolution learns through Known Moves instead of
-- another round of native PP prompts.
local book,Sim,Stamina,Damage,bindStats,Music=...
local Evolution=require("src.core.game3.evolution")
local Scene=require("src.ui.game3.evolution_scene")
local Learn=require("src.core.game3.battle.learn_move")
local Audio=require("src.core.game3.audio")
local Pokemon=require("src.core.game3.pokemon")
local function evolve(s,entry,afterBattle,done)
  local mon=entry.mon
  local before=book.before(s.session,mon)
  local prior=Learn.movesForLevels
  local function filter(m,...)
    if s.evolving and m==mon and Scene._mon==m then return {} end
    return prior(m,...)
  end
  Learn.movesForLevels=filter
  s.releaseEvolution=function()
    if Learn.movesForLevels==filter then Learn.movesForLevels=prior end
    Music.resume(s)
    s.evolving,s.releaseEvolution=nil,nil
  end
  s.evolving=true
  s.attack,s.dodge,s.pendingChannel,s.itemHold=nil,nil,nil,nil
  s.held,s.keys,s.edges={},{},{}
  s.game.input:reset()
  local music=not afterBattle and Music.hold(s)
  Scene.start(mon,entry.toSpecies,{session=s.session,canStop=true,isBattle=not afterBattle,
    savedSong=afterBattle and Audio._mapSong or music and music.id,onDone=function(result)
      if s.closed or s.session~=s.game.session then return end
      s.releaseEvolution()
      s.game.input:reset()
      if result~="evolved" then return done() end
      -- The bridge may have copied the party. Its scene callback carries
      -- the authoritative new form even before writeback to the save.
      book.record(s.session,mon,entry.fromSpecies)
      book.save(s.session,mon,before.slots)
      local slot=entry.partyIndex
      local a=s.fighters[slot] or s.bench[slot]
      if a then
        a.rosterForm,a.pendingForm,a.mimic,a.attack,a.moving=nil,nil,nil,nil,false
        Sim.setSpecies(s.world,a,Pokemon.national(mon.species))
        bindStats(s,a,mon)
        a.battler.partyIndex=slot
        a.label=Pokemon.displayMonName(mon)
        book.refresh(s,a,mon)
        Damage.refreshWalkSpeed(s,a)
        Stamina.refresh(a,mon)
        if s.fighters[slot] then Sim.move(s.world,a,0,0) end
      end
      book.offer(s,mon,before)
      if #s.learn>0 then s.afterLearn=done else done() end
    end})
end
return function(s)
  -- Consume each level once. Cancelling must not queue the same evolution
  -- again at victory unless another level was actually earned.
  s.evolve=function(done,afterBattle)
    local pending=Evolution.pending(s.party,s.leveled,s.session)
    s.leveled={}
    local function advance()
      local entry=table.remove(pending,1)
      if entry then evolve(s,entry,afterBattle,advance) else done() end
    end
    advance()
  end
  s.rewardFlow={afterRewards=function(done)
    local cut=s.cut
    s.cut=nil
    local function checkpoint()
      s.evolve(function()s.cut=cut;done()end)
    end
    if #s.learn>0 then s.afterLearn=checkpoint else checkpoint() end
  end}
end
