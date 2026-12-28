-- Opening shots and dialogue run on presentation time, before AI, damage,
-- escape timers or player actions. The bridge already chose battle music.
local module,lib,Cinema,Groups,Ghost,Vfx,bindings,Transfer=...
local Text=require("src.core.game3.scripting.text_ir")
local function paginate(text)
  local ir=type(text)=="table" and text or Text.fromAscii(text or "")
  return Text.splitPages(Text.toTextBox(ir,{maxWidth=208}))
end
local Tutorial=module("rival_tutorial")(lib,paginate,bindings)
local E={}
local escapes={[0]="STRINGID_PKMNBROKEFREE","STRINGID_ITAPPEAREDCAUGHT",
  "STRINGID_AARGHALMOSTHADIT","STRINGID_SHOOTSOCLOSE"}
function E.capture(s,b,caught,shakes)
  local id=caught and require("src.core.game3.battle.profile").get(s.session).strings.caught
    or escapes[math.min(3,shakes or 0)]
  return paginate(require("src.core.game3.battle.battle_text").get(id,{opponentMon1=b.label}))
end
function E.owner(s,a)
  return s.foeHalf and a.groupSlot>s.foeHalf and s.secondName or s.trainerName
end
function E.closing(s,gain)
  local pages={}
  s.speakers={}
  local function add(id,line,index)
    if not id or s.exhibition then return end
    for _,text in ipairs(paginate(line or require("src.core.game3.scripting.trainers").dialogs(id).defeat)) do
      if text:match("%S") then
        pages[#pages+1]=text
        if s.foeHalf and s.pairTrainers then s.speakers[#pages]=s.pairTrainers[index] end
      end
    end
  end
  add(s.trainerId,s.encounter.defeatText,1)
  add(s.trainerIdB,s.encounter.defeatTextB,2)
  if #pages==0 then pages[1]=s.trainerName.." was defeated!" end
  if not s.exhibition then pages[#pages+1]="You won $"..gain.."!" end
  return pages
end
-- Kanto Rush's lead is already following the trainer. In the standalone
-- mod the whole party starts in its balls. Use the regular switch clock
-- for each throw, including both allies in a two-on-two battle.
local function sendTeam(s,team,delay)
  local index=0
  local function sendNext()
    local actor
    repeat
      index=index+1
      actor=s.world.actors[index]
    until not actor or actor.team==team
    if not actor then
      if team==1 then
        s.intro=0
        if s.group or s.tutorial then Tutorial.update(s) end
      end
      return
    end
    local trainer=team==1 and s.ground.trainer or actor.fieldTrainer
    Transfer.start(s,actor,trainer,"send",sendNext,delay)
    delay=nil
  end
  sendNext()
end

function E.start(s)
  if s.lesson then return end
  local actors=s.world.actors
  if not s.safari then
    s.intro=1
    for _,a in ipairs(actors) do
      if a.team==1 or s.ground.rival then a.withdrawn=true end
    end
    if s.ground.rival then sendTeam(s,2,s.ground.retreatDuration) end
  end
  s.firstBattle=s.encounter.firstBattle
  s.introPrompt=not s.wildIntro
  if s.wild then
    if not s.wildIntro then
      Cinema.startWild(s)
      if not s.towerGhost then s.audio:cry(actors[2],"encounter") end
    end
    s.introText="A wild "..actors[2].label.." attacks!"
    if s.pack then s.introText="A group of "..#s.foes.." wild Pokemon attacks!" end
    if s.safari then s.introText="You spotted a wild "..actors[2].label.."!" end
    if s.towerGhost then Ghost.intro(s) end
  else
    s.trainerName=s.encounter.trainerName or s.encounter.foe.trainerName or "Trainer"
    local other=actors[s.soloPairs and 3 or 4]
    local names=actors[2].label..(other and " and "..other.label or "")
    s.introText=s.trainerName.." sent out "..names.."!"
    if s.foeHalf then
      s.secondName=(require("src.core.game3.scripting.trainers").get(s.trainerIdB) or {}).name or "Trainer"
      s.introText=s.trainerName.." sent out "..actors[2].label.."!"
      s.nextIntro=s.secondName.." sent out "..other.label.."!"
    end
  end
  Tutorial.prepare(s)
  s.tutorialMessage=function()return Tutorial.message(s)end
end
function E.step(s,dt)
  if s.lesson or s.cut or s.menu or s.ball or s.learn[1] then return false end
  if not (s.introPrompt or s.wildIntro or s.tutorial) then
    if not s.group or s.session.modData.field_rush.kantoGroupTutorialSeen then return false end
    Tutorial.group(s)
    if not s.tutorial then return false end
  end
  s.age=s.age+dt
  local edges=s.edges or {}
  local confirm=edges.dodge or edges.upItem or s.game.input:wasPressed("a")
  s.edges,s.keys={},{}
  if s.unveiling then
    Ghost.reveal(s,dt)
  elseif confirm and s.introPrompt then
    if s.nextIntro then s.introText,s.nextIntro=s.nextIntro,nil
    elseif not (s.towerGhost and Ghost.advance(s)) then s.introPrompt=nil end
  elseif confirm and s.tutorial then
    Tutorial.advance(s)
  end
  if s.wildIntro then
    if s.wildIntro.phase~="fishing" then
      s.wildIntro.waitCries=s.pack and Groups.intro(s) or s.shinyEntries~=nil
    end
    Cinema.updateWild(s,dt,Vfx)
    Vfx.update(s,dt)
  end
  if s.intro>0 and not s.wildIntro and not s.introPrompt then
    sendTeam(s,1)
  elseif not s.wildIntro and (s.group or s.tutorial) then
    Tutorial.update(s)
  end
  return true
end
return E
