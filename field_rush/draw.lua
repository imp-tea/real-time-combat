-- Reuse the field renderer's sorted paint callbacks and the original HUD.
-- The stock engine draws the overworld on a GBA canvas, then invokes
-- render.hud on the full window. Never move the trainer to pan the map.
local mod,module,K,lib,Loadout,fx=...
local g=love.graphics
local Camera=fx.camera
local Style=module("hud_style")
local Controls=module("combat_controls",fx.font,mod.drawItemIcon)(K,Loadout,fx.items,Style,fx.bindings,fx.hold)
local Portrait=module("portrait_hud",fx.font)(module("status_hud"),Style,mod.portraitPixels)
local Meters=module("combat_meters",Style)
local Visibility=module("hud_visibility")
-- Mod sandbox graphics can use loaded frames directly without filesystem access.
function Visibility.frameBounds(self,clip,frame)
  -- At Papermon's closer zoom, the transparent padding on a full pose
  -- sheet can fade both portraits even with both fighters in the centre.
  local s=self.s
  if s.paintCamera and s.paintCamera.paper then
    local body=clip.native and lib.bodies[tostring(clip.native.species_id)]
    if body then
      return {x=frame.origin[1]-body.idle_width/2,y=frame.origin[2]-body.idle_height,
        w=body.idle_width,h=body.idle_height}
    end
  end
  return {x=0,y=0,w=frame.rect[3],h=frame.rect[4]}
end
local Attack=module("attack_indicator")(K,fx.vines,fx.rock,fx.zones,fx.finisher,fx.fields)
local Cinema=module("cinematic")
local view=module("view",fx.font)(mod,lib,K,fx.ground,fx.items,Cinema,fx.impact,module("transfer"),
  module("aim_indicator"),fx.vines,fx.electric,fx.emitters,Attack,module("sprite_fitting")(K),fx.setup,
  fx.zones,fx.tricks,fx.finisher,Controls,fx.complex,fx.stats,fx.status,fx.flow,fx.shots,fx.fields,
  fx.water,module("tutorial_highlight"),fx.vermilion,fx.finale,module("confusion_view"),module("tower_ghost"),
  fx.flames,fx.art.SteelMoves,fx.art.DragonMoves,fx.art.MoveArt)
local UI={attack=Attack,bindings=fx.bindings,controls=Controls}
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
  Camera.frame(s,view)
end
local Font=fx.font
local learnPrompt=module("learn_prompt",Font,fx.bindings)
local function banner(text,x,y,w)
  local width=math.min(w-12,Font.measure(text,{small=true})+18)
  local left=math.floor(x-width/2)
  Style.panel(left,y,width,20,true)
  Font.draw(text,left+9,y+2,{small=true,colors=Font.COLOR.NORMAL})
end
local function menu(s,w,h)
  local count=math.min(6,#s.menu)
  local first=math.max(1,math.min(s.cursor-2,#s.menu-count+1))
  local width=math.min(210,w-12)
  local height=count*20+48
  local x,y=math.floor((w-width)/2),math.floor((h-height)/2)
  Style.panel(x,y,width,height)
  local function label(value,left,top,light)
    Font.draw(value,left,top,{small=true,colors=light and Font.COLOR.WHITE or Font.COLOR.NORMAL})
  end
  label("Paused",x+12,y+4)
  label(s.cursor.." / "..#s.menu,x+width-39,y+4)
  for j=first,first+count-1 do
    local row,top=s.menu[j],y+22+(j-first)*20
    if j==s.cursor then
      g.setColor(Style.ink);g.rectangle("fill",x+5,top,width-10,20,3)
    end
    if row.slot then
      local icon=require("src.core.game3.pokemon").monIcon(s.party[row.slot])
      if icon then g.setColor(1,1,1);g.draw(icon.image,icon.quads[0],x+9,top-2,0,.65,.65) end
    end
    label(row.label,x+(row.slot and 35 or 13),top+2,j==s.cursor)
  end
  label((s.keyboard and "Z  Choose" or "A  Choose")..(s.keyboard and "      X  Back" or "      B  Back"),x+12,y+height-22)
end
function UI.hud(s,v)
  if s.cut and s.cut.result or not s.frame or s.evolving or s.choosingReplacement or s.itemPartyOpen or s.captureFlow then return end
  if s.learn[1] and not (s.cut or s.menu or s.lesson) then
    local scale=math.min(v.width/240,v.height/160)
    g.push("all")
    g.translate(math.floor((v.width-240*scale)/2),math.floor((v.height-160*scale)/2))
    g.scale(scale)
    s.hud:begin(240,160,v,v.width,v.height,scale)
    learnPrompt(s,s.learn[1])
    s.hud:finish()
    g.pop()
    return
  end
  if not (s.menu or s.lesson) then
    s.running,s.runElapsed=s.runTime>0,s.runTime
    view.hud(s,v)
    return
  end
  local scale=math.max(1,math.floor(math.min(v.width/334,v.height/212)))
  local w,h=math.floor(v.width/scale),math.floor(v.height/scale)
  g.push("all")
  g.scale(scale)
  s.hud:begin(w,h,v,v.width,v.height,scale)
  if s.lesson then
    local prompts={"A wild Weedle appeared!",s.keyboard and "Use Z / C to select a Poke Ball" or "D-pad up/down to select a Poke Ball",
      "Press X to throw the Poke Ball!",s.page and "Gotcha! Weedle was caught!" or "Poke Ball, go!"}
    banner(prompts[s.lesson],w/2,h-30,w)
  else
    g.setColor(.04,.09,.12,.34);g.rectangle("fill",0,0,w,h)
    menu(s,w,h)
  end
  s.hud:finish()
  g.pop()
end
return UI
