-- Viridian City catching lesson. The engine owns the tutorial flags.
local Sound=...
local Objects=require("src.core.game3.objects")
local M={}
function M.prepare(s,o)
  if not o.oldManTutorial then return true end
  if not o.wild or s.double or s.towerGhost or o.roamer then return false end
  local a,b=s.world.actors[1],s.world.actors[2]
  if b.species~=13 then return false end
  local stage=s.ground
  local red=stage.trainer
  a.x,a.y,a.r,a.speed=red.x,red.y,5,53
  local npc=s.session.map=="FR_VIRIDIAN_CITY" and Objects.find(4)
  if npc then red.x,red.y=npc.px+8-stage.ox,npc.py+8-stage.oy end
  a.withdrawn=true
  s.lesson=1
  return true
end
function M.step(s,dt)
  s.age=s.age+dt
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
return M
