-- The simulation waits while entrances, knockouts and rewards play.
local StatGrowth=require("src.ui.game3.stat_growth")
local C={}
local duration={faint=.24,reveal=.40,wildFaint=.60,toField=.80}
local function phaseDuration(c)
  return c.phase=="toField" and (c.returnDuration or duration.toField) or duration[c.phase]
end
local function ease(t)
  t=math.min(1,math.max(0,t))
  return t*t*(3-2*t)
end
local function phase(c,name)
  c.phase,c.time=name,0
end
local hookDelay,flightTime=.12,.68
function C.startWild(s,hook)
  s.wildIntro={phase=hook and 'fishing' or 'focus',time=0,hook=hook}
  if hook then s.introPrompt=nil end
end

-- Keep the simulation actor at the validated landing. Draw and depth-sort
-- its single real sprite along the arc while the encounter clock is stopped.
function C.fishingPose(s,a)
  local c=s.wildIntro
  if not c or c.phase~='fishing' or a~=s.world.actors[2] then return a.x,a.y,0,0 end
  local t=math.max(0,math.min(1,(c.time-hookDelay)/flightTime))
  local hook=c.hook
  local x=hook.x+(a.x-hook.x)*ease(t)
  local y=hook.y+(a.y-hook.y)*ease(t)
  local buried=1-ease(t/.22)
  local wet=buried+(a.waterTerrain==1 and ease((t-.78)/.22) or 0)
  return x,y,4*26*t*(1-t),buried,wet
end

function C.updateWild(s,dt,vfx)
  local c=s.wildIntro
  local previous=c.time
  c.time=c.time+dt
  if c.phase=='fishing' then
    local audio=require('src.core.game3.audio')
    local se=require('src.core.game3.se_ids')
    if previous<hookDelay and c.time>=hookDelay then
      vfx.dust(s,s.vfx,c.hook.x,c.hook.y,10)
      audio.playSe(se.SE_PUDDLE)
    end
    if c.time>=hookDelay+flightTime then
      local b=s.world.actors[2]
      vfx.dust(s,s.vfx,b.x,b.y,10)
      audio.playSe(b.waterTerrain==1 and se.SE_PUDDLE or se.SE_LEDGE)
      s.audio:cry(b,'encounter')
      s.introPrompt=true
      phase(c,'focus')
    end
    return
  end
  if c.time>=1.15 and not s.introPrompt and not c.waitCries then
    s.wildIntro=nil
  end
end
local knockoutRate=.4
local function beginFaint(s,cut)
  -- Keep the impact animation and effects together on the slow clock.
  cut.phase,cut.time="faint",0
  if s.hitLag>0 then cut.contact=s.hitFeedback end
  s.cut,s.hitLag,s.hitFeedback=cut,0,nil
  s.clock:set("knockout",knockoutRate)
  s.attack,s.dodge=nil,nil
end
function C.start(s,nextName,rewards)
  beginFaint(s,{fallen=s.enemyName,nextName=nextName,wild=not s.trainerId,
    rewards=rewards,rewardIndex=1,returnDuration=math.max(.8,s.ground.retreatDuration or 0)})
end
-- Losses and the Combat Lab have their own result handlers. Play the same
-- slowed contact shot before handing control back, without entering rewards.
function C.finishShot(s)
  if s.finishPlayed or s.cut then return end
  s.finishPlayed=true
  for _,a in ipairs(s.world.actors) do
    if a.hp<=0 and not a.withdrawn then
      beginFaint(s,{actor=a,brief=true})
      return
    end
  end
end
function C.reinforce(s,name,deploy,resume)
  s.cut={phase='announce',time=0,nextName=name,deploy=deploy,resume=resume,reinforcement=true}
  s.attack,s.dodge,s.pendingChannel=nil,nil,nil
end
function C.battleContinues(s)
  local c=s.cut
  if c.nextName or s.rocket and s.rocket:reserve()then return true end
  for i=2,#s.world.actors do
    local foe=s.world.actors[i]
    if foe.team==2 and foe.hp>0 and not foe.withdrawn then return true end
  end
  return false
end
local function returnToPlayer(s)
  local c=s.cut
  s.cut=nil
  if c.resume then c.resume() end
end
local function showOpponent(s)
  local c=s.cut
  if s.rewardFlow and not c.evolutionsDone then
    c.evolutionsDone=true
    if C.battleContinues(s)then
      s.rewardFlow.afterRewards(function()showOpponent(s)end)
      return
    end
    -- Final KO: retain leveledSlots through closing dialogue.
    -- finish() owns the post-battle evolution checkpoint.
  end
  if c.nextName then phase(c,"announce")
  elseif c.groupContinue then returnToPlayer(s)
  elseif s.trainerId then phase(c,"dialogue"); s.page=1
  else phase(c,"wildFaint") end
end
function C.advance(s,sendOut)
  local c=s.cut
  if c.phase=="faintText" or c.phase=="rewards" then
    if c.phase=="rewards" then
      local reward=c.rewards[c.rewardIndex]
      if c.statWindow then
        StatGrowth.handleInput({wasPressed=function(_,key)return key=='a' end})
        if StatGrowth.isOpen() then return end
        c.statWindow=nil
      elseif reward.levelStep then
        StatGrowth.open(reward.mon,reward.levelStep.oldStats,reward.levelStep.newStats)
        c.statWindow=true
        return
      end
      if reward.moveTutorialEnd then
        s.game.session.modData.kantoMoveTutorialSeen=true;s.moveTutorialPending=nil
      end
      if reward.learnedMove and s.rewardFlow then
        s.rewardFlow.assign(reward,function()
          c.rewardIndex=c.rewardIndex+1
          if c.rewards[c.rewardIndex]then phase(c,"rewards")else showOpponent(s)end
        end)
        return
      end
      c.rewardIndex=c.rewardIndex+1
    end
    if c.rewards[c.rewardIndex] then phase(c,"rewards") else showOpponent(s) end
  elseif c.phase=="announce" then
    if c.deploy then c.deploy()else sendOut(s)end
    phase(c,"reveal")
  end
end
function C.closeStats(s)
  if s.cut and s.cut.statWindow then
    StatGrowth.close({silent=true})
    s.cut.statWindow=nil
  end
end
function C.update(s,dt,finish,transfer)
  local c=s.cut
  local hold=phaseDuration(c)
  if not hold then return end
  c.time=c.time+dt
  if c.phase=="faint" then
    local fallen=c.actor or s.world.actors[2]
    fallen.age=c.time
    local cast=c.contact and c.contact.cast
    if cast then cast.age=cast.age+dt end
  end
  if c.time<hold then return end
  if c.phase=="faint" then
    s.clock:set("knockout",nil)
    c.contact=nil
    if c.brief then
      s.cut=nil
    else
      phase(c,"faintText")
      if s.ground.rival then
        local fallen=c.actor or s.world.actors[2]
        transfer.start(s,fallen,fallen.fieldTrainer or s.ground.rival,"recall")
      end
    end
  elseif c.phase=="reveal" then
    returnToPlayer(s)
  elseif c.phase=="wildFaint" then
    if c.resume and not c.groupFinal then returnToPlayer(s) else phase(c,"toField") end
  elseif c.phase=="toField" then
    s.cut=nil
    finish(s,"win")
  end
end
function C.message(s)
  if s.transfer or s.cut and s.cut.brief then return end
  if s.page then return s.pages[s.page] end
  if s.introPrompt then return s.introText end
  if s.tutorialMessage and s.tutorialMessage()then return s.tutorialMessage()end
  if s.outcome then return s.resultText end
  -- Group practice shows the team result, even if the player fell earlier.
  if s.lab and s.group then return end
  if s.world.winner and s.world.winner~=1 and s.finishPlayed and not s.lossRead then
    return s.playerName.." fainted!"
  end
  local c=s.cut
  if not c then return end
  if c.phase=="faintText" then return c.fallen.." fainted!" end
  if c.phase=="rewards" then
    local reward=c.rewards[c.rewardIndex]
    return s.keyboard and reward.keyboardText or reward.text
  end
  if c.phase=="announce" then
    return (c.trainerName or s.trainerName).." sends out "..c.nextName.."!"
  end
end
function C.enemyAlpha(c)
  if c.brief or c.reinforcement then return 1 end
  if c.wild then
    if c.phase=="toField" then return 0 end
    return c.phase=="wildFaint" and 1-ease(c.time/duration.wildFaint) or 1
  end
  if c.phase=="faint" or c.phase=="reveal" then return 1 end
  return 0
end
function C.barAmount(c)
  return 1-C.returnProgress(c)
end
function C.returnProgress(c)
  return c and c.phase=="toField" and ease(c.time/phaseDuration(c)) or 0
end
return C
