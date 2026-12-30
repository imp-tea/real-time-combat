-- A wild battle beside the Route 8 twins. Steer through the actual
-- movement and attack routines, including a sustained push into one twin.
return function(game,U,s,place)
  local w,stage=s.world,s.ground
  local a,b=w.actors[1],w.actors[2]
  local Objects=require("src.core.game3.objects")
  local left,right=Objects.find(12),Objects.find(13)
  assert(left.cellX==40 and right.cellX==41 and left.cellY==3 and right.cellY==3)
  assert(not stage.rival and not stage.partner and #w.actors==2)
  place(a,38,3);place(b,42,5)
  a.lockTarget,b.lockTarget=b.id,a.id
  s.age=s.age+5
  -- Each update builds a fresh frame. Inspect one frozen draw without
  -- modifying the field pool or the sprites submitted to the renderer.
  local function inspect(name)
    local collect=s.frame.collectActors
    local seen
    s.frame.collectActors=function(list,...)
      seen={}
      for _,part in ipairs(list) do
        local npc=part.eventObject
        if npc then
          assert(not seen[npc],"duplicate bystander")
          seen[npc]=part
        end
      end
      return collect(list,...)
    end
    assert(U.still(game,os.getenv("RTB_OUT").."/"..name..".png"))
    s.frame.collectActors=collect
    return seen
  end
  local before=w.beforeActorStep
  local frame=0
  w.beforeActorStep=function(actor,input,dt)
    for k in pairs(input) do input[k]=nil end
    if actor==a then
      if frame>=18 and frame<68 then input.mx=1
      elseif frame>=68 and frame<94 then input.my=1
      elseif frame>=94 and frame<115 then input.mx=1
      elseif frame==126 then input.attack=a.moves[1]
      elseif frame>=206 and frame<230 then input.mx=-1
      elseif frame>=291 and frame<308 then input.mx=1
      elseif frame==314 then input.attack=a.moves[4]
      elseif frame>=372 and frame<406 then input.mx=1 end
    else
      if frame>=92 and frame<118 then input.mx=1
      elseif frame==220 then input.attack=b.moves[4]
      elseif frame>=275 and frame<290 then input.my=1 end
    end
    local target=actor==a and b or a
    input.aimx,input.aimy=target.x,target.y
    before(actor,input,dt)
  end
  local speed,ahp,bhp=game.driverSpeed,a.hp,b.hp
  game.driverSpeed=1
  for i=1,450 do
    frame=i
    game.capturePath=string.format("%s/crowd-%04d.png",os.getenv("RTB_OUT"),i)
    U.wait(1)
    assert(not game.capturePath and s.paintCamera.paper and s.paintCamera.depth and not s.failed)
    if i==60 then
      local seen=inspect("bystanders")
      for _,npc in ipairs({left,right}) do
        local part=assert(seen[npc],"missing bystander")
        assert(part.graphicsId==npc.graphicsId and part.x==npc.cellX*16 and part.y==npc.cellY*16)
      end
    end
    if i>=40 and i<=67 then
      assert(math.abs(a.x+stage.ox+a.r-left.px)<.01 and a.y+stage.oy==left.py+8,
        "fighter did not stop at the visible twin")
    elseif i==120 then
      assert(a.x+stage.ox>left.px+8 and a.y+stage.oy-a.r>=left.py+16,"failed to go around")
    end
  end
  game.driverSpeed=speed
  w.beforeActorStep=before
  print("Route 8",frame,ahp-a.hp,bhp-b.hp)
  assert(a.hp<ahp and b.hp<bhp,"expected both attacks to land")

  -- Separately pan to a newly opened neighbor. Its collision coordinates
  -- are relative to the region, but its sprite starts in town coordinates.
  local town=assert(stage.region.byId.FR_LAVENDER_TOWN)
  assert(town.cover)
  local x,y=(town.ox+10.5)*16-stage.ox,(town.oy+7.5)*16-stage.oy
  a.x,a.y,b.x,b.y=x-32,y+16,x+32,y+16
  stage.region:approach(stage,w)
  local body
  for _,v in ipairs(w.solidBodies) do
    if v.eventObject and v.x==x and v.y==y then body=v end
  end
  assert(body and not town.cover)
  s.age=s.age+5
  local seen=inspect("neighbor")
  local npc=assert(seen[body.eventObject],"missing neighbor")
  assert(npc.x+8==x+stage.ox and npc.y+8==y+stage.oy and not seen[left] and not seen[right])
end
