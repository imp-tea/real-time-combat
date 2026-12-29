-- v0.4.20 has separate paths for item use, party selection, tutor scripts
-- and the TM Case. Keep the host in charge of inventory and script lifetimes.
local mod,runtime,load=...
local Pokemon=require("src.core.game3.pokemon")
local Items=require("src.core.game3.items_data")
local Use=require("src.core.game3.item_use")
local Tutor=require("src.core.game3.move_learn")
local Party=require("src.ui.game3.party_menu")
local Case=require("src.ui.game3.tm_case")
local Data=require("src.core.game3.summary_data")
local Font=require("src.ui.game3.frlg_font")
local Audio=require("src.core.game3.audio")
local function current()
  local game=mod.game
  if game.mods and game.mods.exports.field_rush==mod.exports then return game.session end
end
local function member(s,m)
  if s and m and m.personality then
    for _,p in ipairs(s.party) do if p==m then return true end end
  end
end
-- Limit a view of extra moves to a single synchronous call. In particular
-- a script must never see extra native slots when it saves or replaces one.
local function with(t,k,value,fn,...)
  local old=t[k]
  t[k]=value
  local ok,a,b,c=pcall(fn,...)
  t[k]=old
  if not ok then error(a,0) end
  return a,b,c
end
if require("src.core.game3.profile").active().font.nativeLayout=="rs" then
  load("rs_selector.lua",with,current)
end
load("summary_tab.lua",mod,runtime,current,with)
local function offer(s,m,key,done)
  local book=runtime().book
  Party.showYesNo("Assign to a battle button?",function(yes)
    if not yes then return done() end
    Party.showForgetPrompt("Which button?",book.names(s,m),function(index)
      if index then book.assign(s,{mon=m,key=key,slot=index+1}) end
      done()
    end)
  end)
end
local check,use=Use.checkTmPreflight,Use.useTm
function Use.checkTmPreflight(m,id)
  local s=current()
  if member(s,m) and Items.isTm(id) then
    local status,msg,move,name=runtime().book.check(s,m,id)
    if status then return status,msg,move,name end
  end
  return check(m,id)
end
function Use.useTm(s,bag,id,slot)
  if s and s==current() and member(s,s.party[slot]) and Items.isTm(id) then
    local result=runtime().book.use(s,bag,id,slot)
    if result then return result.ok,result.kind,result.text end
  end
  return use(s,bag,id,slot)
end
local function machine(s,m,slot)
  local result=runtime().book.use(s,Party._bag,Party._item,slot)
  if not result then return false end
  if result.ok then Audio.playFanfare("MUS_LEVEL_UP") end
  Party.showMessage(result.text,function()
    if result.ok then offer(s,m,result.key,Party.close) else Party.mode="use" end
  end)
  return true
end
local status=Tutor.canMonLearnTutorMove
function Tutor.canMonLearnTutorMove(m,tutor)
  local result=status(m,tutor)
  local s=current()
  if result==Tutor.CAN_LEARN_MOVE and member(s,m) and runtime().book.tutorKnown(s,m,Tutor.tutorMove(tutor)) then
    return Tutor.ALREADY_KNOWS_MOVE
  end
  return result
end
local function lesson(s,slot)
  local m=s.party[slot]
  if not member(s,m) or Tutor.canMonLearnTutorMove(m,Party._tutor)~=Tutor.CAN_LEARN_MOVE then return false end
  local id=Tutor.tutorMove(Party._tutor)
  if runtime().book.tutor(s,m,id)~=true then return false end
  if Pokemon.moveSlotCount(m)<4 then Pokemon.teachMove(m,id) end
  Audio.playFanfare("MUS_LEVEL_UP")
  Party.showMessage(Pokemon.displayMonName(m).." learned "..Pokemon.moveName(id).."!",function()
    Party._tutorResult=true
    Party.close()
  end)
  return true
end
local update=Party.update
function Party.update(dt)
  local s=current()
  if s and Party._party==s.party and Party.mode=="move_tutor" and Party._tutorAutoSlot
    and lesson(s,Party._tutorAutoSlot) then
    Party._tutorAutoSlot=nil
    return
  end
  return update(dt)
end
-- A candy can finish its HP animation several frames after consumption.
-- Insert field offers before handing control back to the native level flow.
local pending=setmetatable({},{__mode="k"})
local growth=Party.showStatGrowth
function Party.showStatGrowth(m,old,new,done)
  local state=pending[m]
  pending[m]=nil
  if not state or state.session~=current() then return growth(m,old,new,done) end
  runtime().book.offer(state,m,state.before)
  local function advance()
    local q=table.remove(state.learn,1)
    if not q then return done() end
    Party.showMessage(Pokemon.displayMonName(m).." learned "..q.name.."!",function()
      offer(state.session,m,q.key,advance)
    end)
  end
  return growth(m,old,new,advance)
end
local input=Party.handleInput
function Party.handleInput(i)
  local s=current()
  if not s or Party._party~=s.party or Party._battle or (Party._fadeDir or 0)~=0 or Party._hpAnim or not i:wasPressed("a") then return input(i) end
  local slot=Party.cursor
  local m=s.party[slot]
  if not member(s,m) or Pokemon.isEgg(m) then return input(i) end
  if Party.mode=="move_tutor" and lesson(s,slot) then return end
  if Party.mode=="use" and not Party._onSelect and Party._item then
    if Items.isTm(Party._item) and machine(s,m,slot) then return end
    if Use.fieldUseKind(Party._item,s)=="level" then
      local before=runtime().book.before(s,m)
      local level=m.level
      pending[m]={session=s,before=before,learn={}}
      input(i)
      if m.level==level then pending[m]=nil end
      return
    end
  end
  if Party.mode=="list" and m.moves then
    local list=runtime().book.fieldMoves(s,m)
    if list~=m.moves then return with(m,"moves",list,input,i) end
  end
  return input(i)
end
-- Preserve any existing provider's choice. On a miss, v0.4.20 needs
-- the native party object and a zero-based slot for field scripts.
local FieldMoves=require("src.core.game3.field_moves")
local findUser=FieldMoves.partyMoveUser
function FieldMoves.partyMoveUser(party,move,ctx)
  local user,slot=findUser(party,move,ctx)
  local s=current()
  if not user and s and s.party==party then
    local id=FieldMoves.normalizeMoveId(move)
    if Pokemon.isHmMove(id) then
      for j,m in ipairs(party) do if runtime().book.hm(s,m,id) then return m,j-1 end end
    end
  end
  return user,slot
end
local Ops=require("src.core.game3.scripting.ops_a")
local dispatch=Ops.dispatch
function Ops.dispatch(vm,row)
  if row.op=="givemon" then
    local s=current()
    if s and s.map=="FR_OAKS_LAB" and not s.party[1] then
      local result=dispatch(vm,row)
      local m=s.party[1]
      if m and m.species~=1 and m.species~=4 and m.species~=7 then runtime().book.starter(s,m) end
      return result
    end
  end
  if row.op=="setmonmove" then
    local s=current()
    local slot=require("src.core.game3.scripting.flags").getVar(vm.store,vm.ctx,row[1])+1
    local m=s and s.party[slot]
    if member(s,m) then runtime().book.record(s,m) end
    local result=dispatch(vm,row)
    if member(s,m) then runtime().book.record(s,m) end
    return result
  end
  if row.op=="checkpartymove" and current() then
    local knows=Pokemon.knowsMove
    return with(Pokemon,"knowsMove",function(m,id)
      local s=current()
      return knows(m,id) or member(s,m) and runtime().book.hm(s,m,id)
    end,dispatch,vm,row)
  end
  return dispatch(vm,row)
end
local function describe(draw,...)
  local s=current()
  if not s or Party._party~=s.party or not Party._item or not Items.isTm(Party._item) then return draw(...) end
  local knows=Pokemon.knowsMove
  return with(Pokemon,"knowsMove",function(m,id)
    if member(s,m) and Pokemon.moveFromTmItem(Party._item)==id then
      -- The rules themselves consult native slots for HMs.
      return with(Pokemon,"knowsMove",knows,runtime().book.check,s,m,Party._item)=="knows" or knows(m,id)
    end
    return knows(m,id)
  end,draw,...)
end
local draw,description=Party.draw,Party.slotDescription
function Party.draw(...)return describe(draw,...)end
function Party.slotDescription(...)return describe(description,...)end
local paint=Case.draw
function Case.draw()
  if not Case._session or Case._session~=current() then return paint() end
  local row=Case.list()[Case.cursor]
  local stats=row and runtime().book.preview(Pokemon.moveFromTmItem(row.id))
  if not stats then return paint() end
  local moveDescription=Data.moveDescription
  with(Data,"moveDescription",function(...)return stats.text or moveDescription(...)end,paint)
  local g=love.graphics
  g.push("all")
  g.setColor(.19,.28,.39)
  g.rectangle("fill",7,116,70,37)
  local opts={small=true,colors=Font.COLOR.WHITE}
  for j,label in ipairs({"STA","CD","REACH"}) do
    local y=103+j*12
    Font.draw(label,9,y,opts)
    Font.draw(stats[j],75-Font.measure(stats[j],opts),y,opts)
  end
  g.pop()
end
