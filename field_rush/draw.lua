-- Reuse the field renderer's sorted paint callbacks and the original HUD.
-- The stock engine draws the overworld on a GBA canvas, then invokes
-- render.hud on the full window. Never move the trainer to pan the map.
local mod,module,K,lib,Loadout,fx=...
local g=love.graphics
local Camera=fx.camera
local Style=module("hud_style")
local Controls=module("combat_controls")(K,Loadout,fx.items,Style,fx.bindings,fx.hold)
local Portrait=module("portrait_hud")(module("status_hud"),Style)
local Meters=module("combat_meters",Style)
local Visibility=module("hud_visibility")
-- Mod sandbox graphics can use loaded frames directly without filesystem access.
function Visibility.frameBounds(_,_,frame)
  return {x=0,y=0,w=frame.rect[3],h=frame.rect[4]}
end
local Attack=module("attack_indicator")(K,fx.vines,fx.rock,fx.zones,fx.finisher,fx.fields)
local Safari=module("safari_view")
local Pilot=module("safari_pilot")
local Cinema=module("cinematic")
local view=module("view")(mod,lib,K,fx.ground,fx.items,Cinema,fx.impact,module("transfer"),
  module("aim_indicator"),fx.vines,fx.electric,fx.emitters,Attack,module("sprite_fitting")(K),fx.setup,
  fx.zones,fx.tricks,fx.finisher,Controls,fx.complex,fx.stats,fx.status,fx.flow,fx.shots,fx.fields,
  fx.water,module("tutorial_highlight"),fx.vermilion,fx.finale,module("confusion_view"),module("tower_ghost"),
  Safari,Pilot,fx.flames,fx.art.SteelMoves,fx.art.DragonMoves,fx.art.MoveArt)
local UI={attack=Attack,bindings=fx.bindings,body=view.fieldBody,controls=Controls,props=Safari.props}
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
  if not s.cut and not s.lesson and not s.returnPan and not s.returnedToField then
    s.walkSpeed=s.safari and 53 or a.walkSpeed or a.speed
    if s.transfer or s.safari or s.towerGhost=="hidden" then Cinema.follow(s,dt,s.intro>0 and s.transfer and s.transfer.time>=0) end
  end
  Camera.frame(s,view)
end
local Font=require("src.ui.game3.frlg_font")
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
  label(s.forced and "Choose a replacement" or "Paused",x+12,y+4)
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
  label((s.keyboard and "Z  Choose" or "A  Choose")..(s.forced and "" or s.keyboard and "      X  Back" or "      B  Back"),x+12,y+height-22)
end
function UI.hud(s,v)
  if s.returnPan and s.returnPan.fade then return view.hud(s,v) end
  if s.cut and s.cut.result or not s.frame or s.evolving or s.itemPartyOpen or s.captureFlow then return end
  if not (s.menu or s.learn[1] and not s.cut or s.lesson) then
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
    if s.menu then
      menu(s,w,h)
    else
      local q=s.learn[1]
      local pokemon=require("src.core.game3.pokemon")
      local x,y=math.floor((w-232)/2),math.floor((h-148)/2)
      Style.panel(x,y,232,148,true)
      local function label(value,left,top,bright)
        Font.draw(value,x+left,y+top,{small=true,colors=bright and Font.COLOR.WHITE or Font.COLOR.NORMAL})
      end
      label(pokemon.displayMonName(q.mon).." learned "..q.name,11,4)
      label(q.key and "Choose a field move slot" or "Replace a FireRed move with PP?",11,20)
      for slot=1,5 do
        local top=40+(slot-1)*17
        local active=slot==q.slot
        if active then g.setColor(Style.ink);g.rectangle("fill",x+6,y+top,220,17,2) end
        local text
        if q.key then text=s.learnChoice(s.session,q,slot)
        elseif slot==5 then text="Skip"
        else text=slot.."   "..pokemon.moveName(q.mon.moves[slot]) end
        label(text,13,top,active)
      end
      label(s.keyboard and "Z  Choose        X  Skip" or "A  Choose        B  Skip",11,126)
    end
  end
  s.hud:finish()
  g.pop()
end
return UI
