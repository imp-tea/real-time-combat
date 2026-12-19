-- Reuse the field renderer's sorted paint callbacks and the original HUD.
-- The stock engine draws the overworld on a GBA canvas, then invokes
-- render.hud on the full window. Never move the trainer to pan the map.
local mod,module,K,lib,Loadout,fx=...
local g=love.graphics
local Arena=fx.arena
local Style=module("hud_style")
local Highlight=module("tutorial_highlight")
local Controls=module("combat_controls")(K,Loadout,fx.items,Style)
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
  Safari,Pilot,fx.flames)
local UI={body=view.fieldBody,controls=Controls,props=Safari.props}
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
  if not s.cut and not s.lesson then
    s.walkSpeed=s.safari and 53 or a.walkSpeed or a.speed
    Cinema.follow(s,dt)
  end
  s.frame=view.field(s,240,160)
  Arena.pan(s,s.frame)
end
local Font=require("src.ui.game3.frlg_font")
local function banner(text,x,y,w)
  local width=math.min(w-12,Font.measure(text,{small=true})+18)
  local left=math.floor(x-width/2)
  Style.panel(left,y,width,20,true)
  Font.draw(text,left+9,y+2,{small=true,colors=Font.COLOR.NORMAL})
end
local function dialogue(s,text,w,h)
  local opts={small=true,colors=Font.COLOR.NORMAL}
  local width=math.min(w-12,math.max(145,Font.measure(text,opts)+38))
  local lines=Font.wrap(text,width-34,opts)
  local _,count=lines:gsub("\n","")
  local height=26+count*14
  local x,y=math.floor((w-width)/2),math.floor((h-height)*.48)
  if not s.tutorial then y=h-height-10 end
  Style.panel(x,y,width,height,true)
  Font.draw(lines,x+9,y+5,opts)
  Font.draw(s.keyboard and "Z" or "A",x+width-16,y+height-20,opts)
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
  if s.cut and s.cut.result or not s.frame or s.evolving or s.itemPartyOpen or s.captureFlow then return end
  local scale=math.max(1,math.floor(math.min(v.width/334,v.height/212)))
  local w,h=math.floor(v.width/scale),math.floor(v.height/scale)
  g.push("all")
  g.scale(scale)
  s.hud:begin(w,h,v,v.width,v.height,scale)
  if s.cut or s.lossText then
    local message=s.lossText or Cinema.message(s)
    if s.cut and s.cut.statWindow then
      g.push("all")
      g.translate(math.floor((w-240)/2),math.floor((h-160)/2))
      require("src.ui.game3.stat_growth").draw()
      g.pop()
    end
    if message then dialogue(s,message,w,h) end
    s.hud:finish()
    g.pop()
    return
  end
  if s.wildIntro or s.introPrompt or s.transfer then
    if s.introPrompt and not s.transfer then dialogue(s,s.introText,w,h) end
    s.hud:finish()
    g.pop()
    return
  end
  if s.safari or s.lesson then
    if s.lesson then
      local prompts={"A wild Weedle appeared!",s.keyboard and "Use Z / C to select a Poke Ball" or "D-pad up/down to select a Poke Ball",
        "Press X to throw the Poke Ball!",s.page and "Gotcha! Weedle was caught!" or "Poke Ball, go!"}
      banner(prompts[s.lesson],w/2,h-30,w)
    elseif s.safari.pilot then
      Safari.hud(s,w,h,Controls,Pilot)
    else
      banner(s.enemyName.."   "..(s.safari.reaction or "watching").."   x"..s.safari.balls,w/2,5,w)
      banner(s.notice or (s.keyboard and "1 Bait    2 Rock    4 Ball    Hold R to run" or "LB Bait    RB Rock    RT Ball    Hold Back to run"),w/2,h-28,w)
    end
    s.hud:finish()
    g.pop()
    return
  end
  if s.towerGhost=="hidden" then
    banner(s.keyboard and "A ghost! Hold R to escape" or "A ghost! Hold Back to escape",w/2,6,w)
  else
    Controls.drawMoves(s,s.world.actors[1],w)
    Controls.drawSelectors(s,w,h,fx.flow.outOfTrainerRange(s,s.world.actors[1]))
  end
  s.portraits:draw(w,h,s.moveHud and s.moveHud.w or 0)
  if s.tutorial then
    local kind=s.tutorial.highlights[s.tutorial.index]
    local rect=kind=="moves" and s.moveHud or kind=="stamina" and s.staminaHud
      or kind=="selectors" and {x=2,y=h-Controls.footer,w=w-4,h=Controls.footer-2}
    if rect then Highlight.draw(rect,s.age-s.tutorial.pageStarted) end
    local text=s.tutorialMessage()
    if text then dialogue(s,text,w,h) end
  elseif s.menu or s.learn[1] then
    g.setColor(.04,.09,.12,.34);g.rectangle("fill",0,0,w,h)
    local y=math.floor(h/2)
    if s.menu then
      menu(s,w,h)
    else
      local q=s.learn[1]
      local p=require("src.core.game3.pokemon")
      if q.key then
        banner(p.name(q.mon.species).." learned "..q.name,w/2,y-24,w)
        banner("<  "..s.learnChoice(s.session,q).."  >",w/2,y,w)
      else
        banner("FireRed move  "..q.name,w/2,y-24,w)
        banner(q.slot==5 and "<  Skip  >" or "<  Replace "..p.moveName(q.mon.moves[q.slot]).."  >",w/2,y,w)
      end
    end
  elseif s.notice or s.world.winner or s.runTime>0 then
    banner(s.notice or (s.world.winner and (s.world.winner==1 and "Foe fainted" or "Fainted"))
      or ("Fleeing "..math.floor(s.runTime*100).."%"),w/2,h-61,w)
  end
  s.hud:finish()
  g.pop()
end
return UI
