-- Record a continuous Route 12 round trip at 60 frames per second.
-- Place both fighters once. Only steer through the normal movement controls
-- after that, so collision and water transitions run in the live simulation.
return function(game,U,s,place)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  place(a,10.5,42.5);place(b,8.5,45)
  a.facing,b.facing=0,2
  a.lockTarget,b.lockTarget=nil,nil
  s.age=s.age+5
  assert(b.species==7 and b.waterBlend==0)
  local before=w.beforeActorStep
  local direction=0
  w.beforeActorStep=function(actor,input,dt)
    if actor==b then
      for key in pairs(input) do input[key]=nil end
      input.mx=direction
    end
    before(actor,input,dt)
  end
  local speed=game.driverSpeed
  game.driverSpeed=1
  local frame,enter,leave=0,0,0
  local start
  local function advance()
    frame=frame+1
    assert(frame<600,"failed to cross the channel")
    local old=b.waterBlend
    game.capturePath=string.format("%s/shore-%04d.png",os.getenv("RTB_OUT"),frame)
    U.wait(1)
    assert(not game.capturePath and s.paintCamera.paper and not s.failed)
    local wet=b.waterBlend
    if wet~=old then
      if old==0 or old==1 then start=frame end
      if wet==0 or wet==1 then
        -- The crossing takes .25 s. It can begin halfway through a frame.
        assert(start and math.abs(frame-start+1-15)<=1,"abrupt water transition")
        print("Water transition",start,frame,wet)
        if wet==1 then enter=enter+1 else leave=leave+1 end
        start=nil
      end
    end
  end
  local function hold(ticks,wet)
    direction=0
    for i=1,ticks do
      advance()
      assert(b.waterBlend==wet,"unexpected footing")
    end
  end
  local function walk(x,dx)
    direction=dx
    local target=(x+.5)*16-s.ground.ox
    while (target-b.x)*dx>0 do advance() end
  end
  hold(48,0)
  walk(10.5,1);hold(78,1)
  walk(12.5,1);hold(48,0)
  walk(10.5,-1);hold(60,1)
  walk(8.5,-1);hold(48,0)
  game.driverSpeed=speed
  w.beforeActorStep=before
  print("Crossing",frame,enter,leave)
  assert(enter==2 and leave==2)
end
