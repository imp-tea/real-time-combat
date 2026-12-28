-- The battle bridge infers Safari mode from the visit even when callers
-- omit the flag. The engine must keep its own step budget and native UI.
return function(game,U)
  local visit=require("src.core.game3.safari")
  local bridge=require("src.core.game3.battle_bridge")
  local battle=require("src.core.game3.battle")
  local out,session=game.mods.exports.field_rush,game.session
  assert(visit.enter(session) and visit.isActive(session))
  local steps=visit.steps(session)
  assert(steps>1 and session.safari.balls==30)
  assert(not visit.takeStep(session,game) and visit.steps(session)==steps-1)
  U.wait(12)
  assert(not out.wildlife and not session.safari.secondsLeft)
  assert(not (session.modData and session.modData.fieldRushWildlife))
  assert(bridge.startWild(nil,game,{species=111,level=25},{done=function()end}))
  for _=1,240 do if battle.isActive() or out.active then break end;U.wait(1) end
  local native=battle.getState()
  assert(not out.active and battle.isActive() and native and native.safari,"Safari battle was intercepted")
  print("PASS native safari",steps,visit.steps(session))
end
