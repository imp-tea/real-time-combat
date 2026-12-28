return function(flow)
 local E={}
 function E.cancelRun(s)s.running=nil;s.runElapsed=0 end
 function E.beginRun(s,notice)
  local allowed,reason=flow.canVoluntary(s,s.world.actors[1],'escape')
  if not allowed then notice(s,reason);return end
  s.running=true;s.runElapsed=0
 end
 function E.stepRun(s,dt)
  if not s.running then return end
  if not s.held.back or not flow.canVoluntary(s,s.world.actors[1],'escape')then E.cancelRun(s);return end
  s.runElapsed=s.runElapsed+dt
  if s.runElapsed>=(s.world.escapeHold and s.world.escapeHold(s.world.actors[1]) or 1) then
   E.cancelRun(s)
   if s.canConcede then s.outcome,s.resultText='lose','You conceded the practice battle.'
   else s.outcome,s.resultText='run','Got away safely!' end
  end
 end
 function E.returnToField(s,done)
  E.cancelRun(s)
  s.returnPan={age=0,duration=.8,done=done}
  s.attack,s.dodge,s.pendingChannel=nil,nil,nil;s.held,s.keys={},{}
  s.clock:set('selector',nil);s.clock:set('pause',nil)
  s.game.input:reset()
 end
 function E.resumeCapture(s,done)
  E.returnToField(s,function()
   s.captureTransition,s.returnedToField=nil,nil
   done()
  end)
  s.returnPan.toActor=true
 end
 function E.stepReturn(s,dt,updateView)
  local p=s.returnPan;p.age=math.min(p.duration,p.age+dt)
  -- Land on the exact endpoint before handing off to the field or a scene.
  updateView(s,dt)
  if p.age>=p.duration then
   s.returnPan=nil;s.returnedToField=true;p.done()
  end
 end
 return E
end
