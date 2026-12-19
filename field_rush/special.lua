-- The stock script owns the trip, tutorial flags and completion callback.
-- These encounters never run the combat kernel against the player's party.
local module,Sim,Ground,Sound,Pad=...
local Pokemon=require("src.core.game3.pokemon")
local Objects=require("src.core.game3.objects")
local Player=require("src.core.game3.player")
local Safari=require("src.core.game3.safari")
local Field=module("safari_field")
local Pilot=module("safari_pilot")
local M={pilot=Pilot}
function M.prepare(s,o)
  if not (o.safari or o.oldManTutorial) then return true end
  if not o.wild or s.double or s.towerGhost or o.roamer then return false end
  local w,stage=s.world,s.ground
  local a,b=w.actors[1],w.actors[2]
  local red=stage.trainer
  a.x,a.y,a.r,a.speed=red.x,red.y,5,53
  if o.oldManTutorial then
    if b.species~=13 then return false end
    local npc=s.session.map=="FR_VIRIDIAN_CITY" and Objects.find(4)
    if npc then red.x,red.y=npc.px+8-stage.ox,npc.py+8-stage.oy end
    a.withdrawn=true
    s.lesson=1
    s.focusX,s.focusY=(red.x+b.x)/2,(red.y+b.y)/2
    return true
  end
  if not Safari.isActive(s.session) then return false end
  local sf=Field.start(s.session,b.battler.mon)
  s.safari=sf
  sf.facing=Player.facing
  sf.pilot=Pilot.new(Pokemon.national(b.battler.mon.species))
  if sf.pilot and not Player.surfing then Pilot.dryGround(stage,w) end
  return Ground.placeWild(stage,w,b,Sim,nil,sf.pilot and Pilot.landing(s,Sim))
end
local function lesson(s)
  local i,e=s.game.input,s.edges or {}
  s.edges={}
  if s.ball then
    Sound.capture.step(s)
    if s.page and Sound.capture.canConfirm(s) and (e.dodge or e.upItem or i:wasPressed("a")) then
      return s.finish("catch")
    end
  elseif s.age>=.8 then
    local accept=e.dodge or e.upItem or i:wasPressed("a")
    if s.lesson==1 and accept then s.lesson=2
    elseif s.lesson==2 and (accept or e.downItem) then s.lesson=3
    elseif s.lesson==3 and (e.use or accept) then
      s.lesson=4
      Sound.capture.begin(s,true,4,s.world.actors[2],4)
    end
  end
end
function M.step(s,dt,throw)
  s.age=s.age+dt
  if s.lesson then return lesson(s) end
  if s.outcome then return s.finish(s.outcome) end
  if s.noticeUntil and s.age>=s.noticeUntil then s.notice=nil end
  if s.hitLag>0 then s.hitLag=math.max(0,s.hitLag-dt);return end
  local e=s.edges or {}
  local input=Pad.read(s,s.game.input,dt)
  if input.run then return s.finish("run") end
  if s.safari.pilot then
    if input.dodge then Pilot.press(s,"a",Sim) end
    for j,key in ipairs({"leftshoulder","rightshoulder","triggerleft","triggerright"}) do
      if e[j] then Pilot.press(s,key,Sim) end
    end
    Pilot.update(s,input,dt,Sim,Ground,throw,Field.react)
  else
    if e[1] then Field.press(s,"leftshoulder",throw)
    elseif e[2] then Field.press(s,"rightshoulder",throw)
    elseif e[4] or e.use then Field.press(s,"x",throw) end
    if not s.ball then Field.walk(s,input,dt,Sim) end
  end
end
M.spend=Field.spendBall
M.react=Field.react
return M
