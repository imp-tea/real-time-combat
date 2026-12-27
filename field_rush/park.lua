-- Keep the stock gate, flag, admission cost, transfers and retirement script.
-- Wildlife owns random rolls and elapsed time only during an active visit.
local mod,module,lib,K,Water,UI,Sound,foe=...
local Safari=require("src.core.game3.safari")
local Effects=require("src.core.game3.field_effects")
local View=require("src.core.game3.field_view")
local Field=require("src.core.game3.field")
local Catch=require("src.core.game3.battle.catching")
local Exp=require("src.core.game3.battle.experience")
local H=module("safari_habitat")
local function spawn(row,session)
  local m=foe(row,nil,nil,true)
  m.otId=session.trainerId or session.id
  m.otSecretId=Catch.playerSecretId(session)
  Exp.syncExpToLevel(m)
  return m
end
local wildlife=module("safari_wildlife",{makeFieldFoe=spawn})(H,lib,K.combat_shapes,Water)
local view=module("safari_overworld_view")(lib,UI.body,UI.props,UI.controls,Water)
-- The native encounter table already contains any installed pool edits.
local api=module("safari_overworld")(mod,H,wildlife,view,{resolvePool=function()end,activeWeights=function(p)return p.weights end},Sound.capture,UI.bindings)
local M={}
local prior,collect,owner
local function detach()
  if Effects.collectActors==collect then Effects.collectActors=prior end
  collect,prior,owner=nil,nil,nil
end
local function attach(game)
  local base=Effects.collectActors
  local function paint(list,x,y)
    base(list,x,y)
    if collect~=paint or mod.exports.active then return end
    local s=api.current()
    if not s or s.game~=game or game.session~=s.session or game.session.map~=s.map then return end
    s.camera={x=x,y=y,w=View._viewW or 240,h=View._viewH or 160}
    view.collect(s,list,wildlife)
  end
  prior,collect,owner=base,paint,game
  Effects.collectActors=paint
end
local function ours(session)
  return owner and owner.session==session and owner.mods.exports.field_rush==mod.exports and api.current()
end
local step,poll=Safari.takeStep,Field.pollSafariBalls
function Safari.takeStep(session,game)
  if ours(session) and api.enabled(owner) then return false end
  return step(session,game)
end
function Field.pollSafariBalls(game)
  if owner and (not game or game==owner) and ours(owner.session) then return false end
  return poll(game)
end
function M.tick(game,dt,busy)
  if owner and owner~=game then detach() end
  api.update(game,dt,busy)
  local s=api.current()
  if s and not collect then attach(game) elseif not s and collect then detach() end
  mod.exports.wildlife=s
end
function M.event(game,e)
  if e.key then return api.key(game,e) end
  return api.pad(game,e)
end
function M.speed(frames)
  local s=api.current()
  if s and s.sneak and api.free() then return math.max(26,frames) end
  return frames
end
M.hud=api.hud
return M
