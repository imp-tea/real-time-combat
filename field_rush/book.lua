-- Known Moves uses the conversion's page, with all assignments namespaced
-- under this mod. A stock save starts with its own four native moves.
local mod,module,profile,lib,Loadout,native,K,moves=...
local Pokemon=require("src.core.game3.pokemon")
local Font=require("src.ui.game3.frlg_font")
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
function B.choice(session,q)
  if q.slot==5 then return "Keep in Known Moves" end
  local key=B.slots(session,q.mon)[q.slot]
  return "Slot "..q.slot.."  "..(key and lib.moves[key].name or "Empty")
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
local pageFor=module("summary_moves")(lib,B,function()return menu.keyboard end,
  module("move_summaries"),native,K.behaviors.pushDistance)
local function select(s,from,step)
  local party=s.session.party
  for j=1,#party do
    local index=(from+j*step-1)%#party+1
    local mon=party[index]
    if mon.personality and not Pokemon.isEgg(mon) then
      s.mon,s.index=mon,index
      s.page=pageFor(s.session,mon)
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
  local input=s.game.input
  if s.page.mode=="list" then
    if input:wasPressed("left") then select(s,s.index,-1);return end
    if input:wasPressed("right") then select(s,s.index,1);return end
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
  g.setColor(.19,.28,.39);g.rectangle("fill",0,0,240,160)
  g.setColor(.77,.84,.91);g.rectangle("fill",0,16,240,144)
  g.setColor(.96,.96,.98);g.rectangle("fill",120,17,120,114)
  g.rectangle("fill",4,19,112,80,3)
  label("KNOWN MOVES",6,0,true)
  label("< Party >",79,0,true)
  label((s.keyboard and "P" or "Y").."   Pairs   "..(data(s.session).soloPairs and "1 vs 2" or "2 vs 2"),141,0,true)
  local icon=Pokemon.monIcon(s.mon)
  if icon then
    g.setColor(1,1,1)
    g.draw(icon.image,icon.quads[math.floor(love.timer.getTime()*4)%icon.frames],5,17)
  end
  label(Pokemon.displayMonName(s.mon),38,20)
  label("Lv."..s.mon.level.."     "..s.index.."/"..#s.session.party,38,33)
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
function B.open(game,keyboard)
  if menu or require("src.core.game3.battle").isActive() then return false end
  local index=1
  if Summary.isOpen() then
    if Summary._mode=="select_move" then return false end
    local current=(Summary._party or {})[Summary._cursor]
    index=nil
    for j,m in ipairs(game.session.party) do if m==current then index=j end end
    if not index then return false end
  elseif Stack.busy() or Field.isLocked() or not Field.running or require("src.core.game3.player").moving then
    return false
  end
  local s={session=game.session,game=game,keyboard=keyboard,axes={}}
  if not select(s,index-1,1) then return false end
  s.update=function(self)safe(self,update)end
  s.exit=function()menu,mod.exports.book=nil,nil end
  if not mod.ui.push(game,"FieldRushMoves",s) then return false end
  menu,mod.exports.book=s,s
  return true
end
local buttons={leftshoulder=1,rightshoulder=2,triggerleft=3,triggerright=4}
function B.event(game,e)
  if not menu or menu.game~=game then return false end
  local slot=tonumber(e.key) or buttons[e.button or e.axis]
  if e.key=="p" or e.button=="y" then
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
