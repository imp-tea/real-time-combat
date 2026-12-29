-- Known Moves uses the conversion's page, with all assignments namespaced
-- under this mod. A stock save starts with its own four native moves.
local mod,module,profile,lib,Loadout,native,K,moves,bindings,Font=...
local Pokemon=require("src.core.game3.pokemon")
local Summary=require("src.ui.game3.summary_menu")
local Field=require("src.core.game3.field")
local Stack=require("src.ui.game3.stack")
local g=love.graphics
local B={cost=Loadout.cost}
local function data(session)
  session.modData=session.modData or {}
  local d=session.modData.field_rush or {passives={}}
  session.modData.field_rush=d
  return d
end
local function remember(session,m)
  local proxy={modData=data(session),bag=session.bag}
  local h=Loadout.remember(proxy,m)
  -- Include supported native tutor and TM selections even on old saves.
  for _,key in ipairs(moves(m)) do h.known[key:match(":(MOVE_.+)$")]=true end
  return proxy
end
function B.slots(session,m)
  if not m.personality then return moves(m) end
  local proxy=remember(session,m)
  local explicit=proxy.modData.kantoExplicitLoadouts
  if explicit and explicit[Loadout.identity(m)] then
    local keys=Loadout.equipped(proxy,m)
    if next(keys) then return keys end
  end
  local keys=moves(m)
  if #keys==0 then keys=Loadout.equipped(proxy,m) end
  return keys
end
function B.equipped(session,m)
  return B.slots(session,m),Loadout.available(remember(session,m),m)
end
function B.save(session,m,slots)
  Loadout.save(remember(session,m),m,slots,true)
end
-- Compare move names across forms. A change in the species prefix alone
-- should never generate a second prompt for the same move.
local function canonical(key)return key:match(":(MOVE_.+)$")end
-- Species prefixes change on evolution. Preserve the remaining cooldown
-- of the same technique and give genuinely new techniques their own delay.
function B.refresh(s,a,m)
  local keys=B.slots(s.session,m)
  if a.rosterForm then a.rosterForm.moves=keys;return end
  local old={}
  for key,time in pairs(a.cooldowns) do
    local move=canonical(key)
    if move then old[move]=math.max(old[move] or 0,time) end
  end
  a.moves,a.cooldowns={},{}
  for slot,key in pairs(keys) do
    local mimic=a.mimic
    a.moves[slot]=mimic and key==mimic.original and lib.moves[mimic.alias] and mimic.alias or key
    a.cooldowns[key]=old[canonical(key)] or K.sim.config(lib.moves[key]).cooldown or 0
  end
end
function B.before(session,m)
  if not m.personality or Pokemon.isEgg(m) then return end
  local slots,options=B.equipped(session,m)
  local known={}
  for _,key in ipairs(options) do known[canonical(key)]=true end
  return {known=known,slots=slots}
end
function B.offer(s,m,before)
  if not before then return end
  local saved=false
  for _,key in ipairs(Loadout.available(remember(s.session,m),m)) do
    if not before.known[canonical(key)] then
      if not saved then
        B.save(s.session,m,before.slots)
        saved=true
      end
      before.known[canonical(key)]=true
      s.learn[#s.learn+1]={mon=m,key=key,name=lib.moves[key].name,slot=5}
    end
  end
end
function B.assign(session,q)
  local slots=B.slots(session,q.mon)
  for j=1,4 do if slots[j]==q.key then slots[j]=nil end end
  slots[q.slot]=q.key
  B.save(session,q.mon,slots)
end
function B.choice(session,q,slot)
  if slot==5 then return "Keep in Known Moves" end
  local key=B.slots(session,q.mon)[slot]
  return "Slot "..slot.."  "..(key and lib.moves[key].name or "Empty")
end
function B.record(session,m,from)
  if from then Loadout.evolved(remember(session,m),m,from) else remember(session,m) end
end
-- Reuse the conversion's rules with our per-save namespace. Its hook
-- registrations stay local. No private hooks are added to the host.
local handlers={}
local adapter={cost=B.cost}
function adapter.available(session,m)return Loadout.available(remember(session,m),m)end
function adapter.taughtMachines(session,m)
  return Loadout.taughtMachines({modData=data(session)},m)
end
function adapter.learnMachine(session,m,key)
  local slots=B.slots(session,m)
  if not Loadout.learnMachine(remember(session,m),m,key) then return false end
  B.save(session,m,slots)
  return true
end
function B.starter(session,m)
  if not m.personality or not lib.fieldMoves[tostring(Pokemon.national(m.species))] then return end
  local proxy=remember(session,m)
  local slots=B.slots(session,m)
  -- Only a new attack from the starter rule should override native defaults.
  local prior={}
  for _,key in ipairs(Loadout.available(proxy,m)) do prior[key]=true end
  Loadout.trainStarter(proxy,m)
  for _,key in pairs(Loadout.equipped(proxy,m)) do
    if not prior[key] then
      slots[math.min(#slots+1,4)]=key
      B.save(session,m,slots)
      return
    end
  end
end
local function unhandled()end
local examples
local summaries=module("move_summaries")
module("machines")({hooks={wrap=function(_,name,fn)handlers[name]=fn end}},lib,adapter,native,
  nil,nil,function(_,_,_,map)examples=map end,summaries)
function B.preview(id)
  local key=examples[id]
  if not key then return end
  local row=lib.moves[key]
  local t=row.adaptation
  local cost=tostring(B.cost(key))
  if t.channel and t.pulse_cost then cost=t.pulse_cost.."/pulse"
  elseif t.revision=="solar" or t.revision=="hydro" then cost="20/s" end
  local reach=t.kind~="self" and (t.range or 0)>0 and t.range.."px" or "---"
  return {cost,t.cooldown.."s",reach,text=summaries[key:match(":MOVE_(.+)$")] or row.field_description}
end
function B.hm(session,m,id)
  if not Pokemon.isHmMove(id) or Pokemon.isEgg(m) then return false end
  local known=adapter.taughtMachines(session,m)
  return known and known[require("src.core.game3.constants.firered.moves").byId.MOVE_[id]]
end
function B.fieldMoves(session,m)
  return handlers["party.field_moves"](function()return m.moves end,session,m,m.moves)
end
function B.check(session,m,id)return handlers["item.tm_check"](unhandled,session,m,id)end
function B.use(session,bag,id,slot)return handlers["item.tm_use"](unhandled,session,bag,id,slot)end
function B.tutorKnown(session,m,id)return handlers["party.tutor_known"](unhandled,session,m,id)end
function B.tutor(session,m,id)return handlers["party.tutor_unlock"](unhandled,session,m,id)end
function B.names(session,m)
  local names={}
  local slots=B.slots(session,m)
  for j=1,4 do names[j]=slots[j] and lib.moves[slots[j]].name or "---" end
  return names
end
local menu
local ui=module("summary_ui",Font)
local hooks={}
local controls=module("controls_menu",{hooks={wrap=function(_,name,fn)hooks[name]=fn end}},bindings,ui)
local choices={"Use item","Trainer pairs","Controls","Battlefield"}
local modes={"auto","always","field"}
local modeNames={auto="Automatic",always="Always arenas",field="Overworld only"}
local function options(s)
  local input=s.game.input
  local d=data(s.session)
  if input:wasPressed("b") or input:wasPressed("start") then s.option=nil
  elseif input:wasPressed("up") then s.option=(s.option-2)%#choices+1
  elseif input:wasPressed("down") then s.option=s.option%#choices+1
  elseif input:wasPressed("a") or input:wasPressed("left") or input:wasPressed("right") then
    if s.option==1 then d.holdToUse=not d.holdToUse
    elseif s.option==2 then d.soloPairs=not d.soloPairs
    elseif s.option==4 then
      local pos=d.arenaMode=="always" and 2 or d.arenaMode=="field" and 3 or 1
      d.arenaMode=modes[(pos-1+(input:wasPressed("left") and -1 or 1))%3+1]
    else controls.keyboard=s.keyboard;controls.show() end
  end
end
local function drawOptions(s)
  local d=data(s.session)
  local values={d.holdToUse and "Hold 0.5 s" or "Press",
    d.soloPairs and "1 vs 2" or "2 vs 2","Change",modeNames[d.arenaMode] or modeNames.auto}
  ui.fill(0,0,240,160,244,250,249)
  ui.fill(0,0,240,19,8,104,163)
  ui.text("BATTLE OPTIONS",8,2,ui.white,true)
  for index,label in ipairs(choices) do
    local y=23+index*19
    if index==s.option then ui.fill(3,y-1,234,17,255,234,145) end
    ui.text(label,11,y,ui.blue)
    ui.right(values[index],229,y)
  end
  ui.center(s.keyboard and "Z  Change      X  Back" or "A  Change      B  Back",0,135,240,ui.blue)
end
local details=module("move_details",ui,Loadout,native,K.behaviors,module("balance"))
B.costLabel=Loadout.costLabel
local pageFor=module("summary_moves")(lib,B,function()
  if menu then return menu.keyboard end
  return mod.exports.active.keyboard
end,
  module("move_summaries"),ui,module("stamina"),details,bindings)
-- FireRed has no custom Moves tab hook. Keep its party cursor, portrait,
-- page slides and Skills tab. Only replace the contents and input of the
-- settled Moves tab, and only during this mandatory party selection.
function B.replacement(battle)
  local Chrome=require("src.ui.game3.summary_chrome")
  local Dex=require("src.ui.game3.pokedex_chrome")
  local Data=require("src.core.game3.summary_data")
  local previous,handle=Summary.draw,Summary.handleInput
  local selected,page
  local function ready()
    if not battle.choosingReplacement or not Summary.isOpen() or Summary._nativeDelegate
      or Summary._page~=Summary.PAGE_MOVES or Summary._slide.active then return end
    local mon=Summary._party[Summary._cursor]
    if not mon or mon~=battle.party[Summary._cursor] or Pokemon.isEgg(mon) then return end
    if mon~=selected then
      selected=mon
      page=pageFor(battle.session,mon,"view")
    end
    return page
  end
  local function input(keys)
    if ready() and page.handleInput(keys,true) then return end
    return handle(keys)
  end
  local function draw()
    previous()
    if not ready() then return end
    local shiny=Data.isShiny(selected)
    -- Repaint the native move rows behind the field list. Leave the
    -- portrait, gender, level and tab indicator on the left intact.
    g.push("all")
    local x,y=g.transformPoint(120,16)
    local r,b=g.transformPoint(240,160)
    g.intersectScissor(x,y,r-x,b-y)
    Chrome.drawBg3("info",shiny)
    Chrome.drawLayer("moves",0,shiny)
    g.pop()
    g.push("all")
    x,y=g.transformPoint(153,0)
    r,b=g.transformPoint(240,16)
    g.intersectScissor(x,y,r-x,b-y)
    Chrome.drawBg3("info",shiny)
    Chrome.drawLayer("moves",0,shiny)
    Dex.drawControlInfo(page.controls(),236,1)
    g.pop()
    page.draw()
  end
  Summary.draw,Summary.handleInput=draw,input
  battle.releaseSummary=function()
    if Summary.draw==draw then Summary.draw=previous end
    if Summary.handleInput==input then Summary.handleInput=handle end
    battle.releaseSummary=nil
  end
end
local function select(s,from,step)
  local party=s.party
  for j=1,#party do
    local index=(from+j*step-1)%#party+1
    local mon=party[index]
    if mon.personality and not Pokemon.isEgg(mon) then
      s.mon,s.index=mon,index
      s.page=pageFor(s.session,mon,s.viewOnly and "view" or nil)
      s.passive=profile.passive(s.session,mon)
      return true
    end
  end
end
local function close(s)
  if s.game.stack:top()==s then s.game.stack:pop() end
end
local function update(s)
  if s.session~=s.game.session or s.failed then return close(s) end
  -- The opening tick can also contain field presses (e.g. run + left).
  -- Leave their held/released state intact for when the field resumes.
  if s.opening then s.opening=nil;return end
  local input=s.game.input
  if controls.active then controls.update();controls.handleInput(input);return end
  if input:wasPressed("start") then return close(s) end
  if s.option then return options(s) end
  if s.page.mode=="list" then
    if input:wasPressed("l") then select(s,s.index,-1);return end
    if input:wasPressed("r") then select(s,s.index,1);return end
  end
  if not s.page.handleInput(input) then close(s) end
end
local function label(text,x,y,white)
  Font.draw(text,x,y,{small=true,colors=white and Font.COLOR.WHITE or Font.COLOR.NORMAL})
end
local function draw(s,v)
  g.setColor(.08,.14,.18)
  g.rectangle("fill",0,0,v.width,v.height)
  local scale=math.min(v.width/240,v.height/160)
  g.translate(math.floor((v.width-240*scale)/2),math.floor((v.height-160*scale)/2))
  g.scale(scale)
  if controls.active then return controls.draw() end
  if s.option then return drawOptions(s) end
  g.setColor(.19,.28,.39);g.rectangle("fill",0,0,240,160)
  g.setColor(.77,.84,.91);g.rectangle("fill",0,16,240,144)
  g.setColor(.96,.96,.98);g.rectangle("fill",120,17,120,114)
  g.rectangle("fill",4,19,112,80,3)
  label("KNOWN MOVES",6,0,true)
  label(s.keyboard and "Q/E Party" or "LB/RB Party",88,0,true)
  label(s.viewOnly and "View only" or s.keyboard and "O Options" or "Y Options",177,0,true)
  local icon=Pokemon.monIcon(s.mon)
  if icon then
    g.setColor(1,1,1)
    g.draw(icon.image,icon.quads[math.floor(love.timer.getTime()*4)%icon.frames],5,17)
  end
  label(Pokemon.displayMonName(s.mon),38,20)
  label("Lv."..s.mon.level.."     "..s.index.."/"..#s.party,38,33)
  g.setColor(.28,.37,.53);g.rectangle("fill",4,49,112,16)
  label(s.passive.name,9,49,true)
  label(Font.wrap(s.passive.description,104,{small=true}),8,65)
  s.page.draw()
end
local function safe(s,fn,...)
  local ok,err=pcall(fn,s,...)
  if not ok then s.failed=true;mod.log:warn("Moves page: "..tostring(err)) end
end
function B.hud(game,v)
  if not menu or menu.game~=game then return end
  local depth=g.getStackDepth()
  g.push("all");safe(menu,draw,v)
  while g.getStackDepth()>depth do g.pop() end
end
function B.open(game,keyboard,battle)
  if menu or require("src.core.game3.battle").isActive() then return false end
  local index=1
  local party=battle and battle.party or game.session.party
  if Summary.isOpen() then
    local screen=Summary._nativeDelegate or Summary
    if screen._mode=="select_move" or screen._state=="select" or screen._state=="notice" then return false end
    local current=(screen._party or {})[screen._cursor]
    index=nil
    for j,m in ipairs(party) do if m==current then index=j end end
    if not index then return false end
  elseif battle then
    local list=require("src.ui.game3.party_menu")
    if not list.open or list.mode~="battle_faint" then return false end
    index=list.cursor
    if not party[index] or Pokemon.isEgg(party[index]) then return false end
  elseif Stack.busy() or Field.isLocked() or not Field.running then
    return false
  end
  local s={session=game.session,party=party,viewOnly=battle~=nil,game=game,keyboard=keyboard,axes={},opening=true}
  if not select(s,index-1,1) then return false end
  s.update=function(self)safe(self,update)end
  s.exit=function()controls.active=nil;menu,mod.exports.book=nil,nil end
  if not mod.ui.push(game,"FieldRushMoves",s) then return false end
  menu,mod.exports.book=s,s
  return true
end
function B.event(game,e)
  if not menu or menu.game~=game then return false end
  if controls.active then
    local hook=hooks[e.key and "input.key" or "input.gamepad"]
    return hook(function()return false end,game,e)
  end
  if e.phase=="pressed" then menu.keyboard=e.key~=nil end
  if not menu.viewOnly and (e.key=="o" or e.button=="y") then
    if e.phase=="pressed" and not e.isrepeat then menu.option=not menu.option and 1 or nil end
    return true
  end
  if menu.option then return false end
  if not menu.viewOnly and e.key=="p" then
    if e.phase=="pressed" and not e.isrepeat then
      local d=data(menu.session)
      d.soloPairs=not d.soloPairs
    end
    return true
  end
  if e.key=="m" then
    if e.phase=="pressed" then close(menu) end
    return true
  end
  if (e.key=="q" or e.key=="e" or e.button=="leftshoulder" or e.button=="rightshoulder") and menu.page.mode=="list" then
    if e.phase=="pressed" then select(menu,menu.index,(e.key=="q" or e.button=="leftshoulder") and -1 or 1) end
    return true
  end
  if menu.viewOnly then return false end
  local slot=bindings.moveSlot[bindings.shortcut(e.key or e.button or e.axis,not e.key)]
  if not slot or slot<1 or slot>4 then return false end
  local down=e.phase=="pressed" or e.phase=="axis" and e.value>.35
  if down and not menu.axes[slot] then
    menu.keyboard=e.key~=nil
    safe(menu,function(s)s.page.assign(slot)end)
  end
  menu.axes[slot]=down
  return true
end
return B
