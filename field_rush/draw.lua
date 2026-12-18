-- Reuse the field renderer's sorted paint callbacks and the original HUD.
-- The stock engine draws the overworld on a GBA canvas, then invokes
-- render.hud on the full window. Never move the trainer to pan the map.
local mod,module,K,lib,Loadout,fx=...
local g=love.graphics
local Arena=fx.arena
local Style=module("hud_style")
local Controls=module("combat_controls")(K,Loadout,fx.items,Style)
local Portrait=module("portrait_hud")(module("status_hud"),Style)
local Meters=module("combat_meters",Style)
local Visibility=module("hud_visibility")
-- Mod sandbox graphics can use loaded frames directly without filesystem access.
function Visibility:frameBounds(_,frame)
  return {x=0,y=0,w=frame.rect[3],h=frame.rect[4]}
end
local Attack=module("attack_indicator")(K,fx.vines,fx.rock,fx.zones,fx.finisher,fx.fields)
local view=module("view")(mod,lib,K,fx.ground,fx.items,module("cinematic"),fx.impact,module("transfer"),
  module("aim_indicator"),fx.vines,fx.electric,fx.emitters,Attack,module("sprite_fitting")(K),fx.setup,
  fx.zones,fx.tricks,fx.finisher,Controls,fx.complex,fx.stats,fx.status,fx.flow,fx.shots,fx.fields,
  fx.water,module("tutorial_highlight"),fx.vermilion,fx.finale,module("confusion_view"),module("tower_ghost"),
  nil,nil,fx.flames)
local UI={}
function UI.update(s,dt)
  local a=s.world.actors[1]
  local b=K.sim.target(s.world,a) or s.world.actors[2]
  s.targetId,s.foe,s.enemyName=b.id,b.battler.mon,b.label
  s.mon,s.playerName=a.battler.mon,a.label
  s.enemySlot=b.groupSlot
  if not s.hud then
    s.hud=Visibility.new(s,mod)
    s.meters=Meters.new(s)
    s.portraits=Portrait.new(s,fx.finisher.memory)
  end
  s.meters:update(dt)
  s.portraits:update(dt)
  s.frame=view.field(s,240,160)
  Arena.pan(s,s.frame)
end
function UI.draw(s)
  if s.evolving or not s.frame then return end
  local list={}
  s.frame.collectActors(list)
  table.sort(list,function(a,b)
    local x,y=a.sortY or a.y,b.sortY or b.y
    if x==y then return a.i<b.i end
    return x<y
  end)
  local cx,cy=s.camera.x,s.camera.y
  g.push("all")
  for _,actor in ipairs(list) do actor:draw(cx,cy) end
  if s.double then
    for _,a in ipairs(s.world.actors) do
      if a.hp>0 then
        local x,y=math.floor(a.x+s.ground.ox-cx),math.floor(a.y+s.ground.oy-cy)
        g.setColor(.05,.12,.14,.95);g.rectangle("fill",x-10,y+3,20,4)
        if a.team==1 then g.setColor(.32,1,.77) else g.setColor(1,.49,.31) end
        g.rectangle("fill",x-9,y+4,math.ceil(18*a.hp/a.maxHP),2)
      end
    end
  end
  g.pop()
end
local Font=require("src.ui.game3.frlg_font")
local function banner(text,x,y,w)
  local width=math.min(w-12,Font.measure(text,{small=true})+18)
  local left=math.floor(x-width/2)
  Style.panel(left,y,width,20,true)
  Font.draw(text,left+9,y+2,{small=true,colors=Font.COLOR.NORMAL})
end
function UI.hud(s,v)
  if not s.frame or s.evolving or s.itemPartyOpen then return end
  local scale=math.max(1,math.floor(math.min(v.width/334,v.height/212)))
  local w,h=math.floor(v.width/scale),math.floor(v.height/scale)
  g.push("all")
  g.scale(scale)
  s.hud:begin(w,h,v,v.width,v.height,scale)
  if s.towerGhost=="hidden" then
    banner(s.keyboard and "A ghost! Hold R to escape" or "A ghost! Hold Back to escape",w/2,6,w)
  else
    Controls.drawMoves(s,s.world.actors[1],w)
    Controls.drawSelectors(s,w,h,fx.flow.outOfTrainerRange(s,s.world.actors[1]))
  end
  s.portraits:draw(w,h,s.moveHud and s.moveHud.w or 0)
  if s.menu or s.learn[1] then
    g.setColor(.04,.09,.12,.34);g.rectangle("fill",0,0,w,h)
    local y=math.floor(h/2)
    if s.menu then
      banner("Paused",w/2,y-36,w)
      banner("<  "..s.menu[s.cursor].label.."  >",w/2,y-12,w)
      banner(s.keyboard and "Z  Choose     X  Back" or "A  Choose     B  Back",w/2,y+12,w)
    else
      local q=s.learn[1]
      local p=require("src.core.game3.pokemon")
      banner(p.name(q.mon.species).." learns "..q.name,w/2,y-24,w)
      banner(q.slot==5 and "<  Skip  >" or "<  Replace "..p.moveName(q.mon.moves[q.slot]).."  >",w/2,y,w)
    end
  elseif s.notice or s.world.winner or s.runTime>0 then
    banner(s.notice or (s.world.winner and (s.world.winner==1 and "Foe fainted" or "Fainted"))
      or ("Fleeing "..math.floor(s.runTime*100).."%"),w/2,h-61,w)
  end
  s.hud:finish()
  g.pop()
end
return UI
