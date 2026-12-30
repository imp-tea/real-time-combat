-- Time complete rendered frame intervals on Route 1, including presentation.
-- Keep timings diagnostic. Hardware and background load affect the results.
return function(game,U,out)
  local pipes=require("src.render.Pipelines")
  local bridge=require("src.core.game3.battle_bridge")
  local id="papermon:hd"
  local paper=game.mods.exports.papermon
  if paper then assert(pipes.worldPipeline()==id) end
  local original,draw,speed=paper and pipes.level(id),love.draw,game.driverSpeed
  game.session.modData.field_rush=game.session.modData.field_rush or {}
  game.session.modData.field_rush.arenaMode="field"
  game.driverSpeed=1
  local frames=0
  love.draw=function(...)
    frames=frames+1
    return draw(...)
  end
  U.wait(3)
  print("Window",love.graphics.getDimensions())
  local now=love.timer.getTime
  local function measure(mode,phase,step,done)
    local samples={}
    local before=frames
    repeat
      local start=now()
      if #samples==0 and step then step() end
      U.wait(1)
      samples[#samples+1]=(now()-start)*1000
      assert(#samples<600,"stalled "..phase)
    until done(#samples)
    assert(frames-before==#samples,"expected one rendered frame per simulation step")
    local first=samples[1]
    table.sort(samples)
    local n=#samples
    print("FRAME_MS",mode,phase,n,("first %.2f median %.2f p95 %.2f max %.2f"):format(
      first,samples[math.ceil(n*.5)],samples[math.ceil(n*.95)],samples[n]))
  end
  -- Repeat in reverse order to distinguish first-use costs from later pans.
  for _,level in ipairs(paper and {1,3,3,1} or {0,0}) do
    local mode=level==1 and "3D" or level==3 and "HGSS" or "flat"
    if paper then pipes.setLevel(id,level) end
    U.wait(30)
    measure(mode,"field",nil,function(n) return n==60 end)
    local s,setup
    measure(mode,"entry",function()
      local before=now()
      assert(bridge.startWild(nil,game,{species=19,level=4},{}))
      setup=(now()-before)*1000
      s=assert(out.active)
    end,function() return s.age>=.45 end)
    print("START_WILD_MS",mode,setup)
    for _=1,400 do
      if s.world.time>0 then break end
      if s.introPrompt or s.tutorial then game:keypressed("z");U.wait(1);game:keyreleased("z") end
      U.wait(1)
    end
    local start=s.world.time
    assert(start>0)
    if paper then assert(s.paintCamera.paper and s.paintCamera.depth) end
    measure(mode,"combat",nil,function(n) return n==240 end)
    assert(out.active==s and s.world.time>start and not s.failed)
    if paper then assert(s.paintCamera.paper and s.paintCamera.depth) end
    local returned
    measure(mode,"exit",function()
      s.toField(function() returned=true end)
    end,function() return returned end)
    s.finish("run")
    U.wait(90)
    assert(not out.active and not s.failed)
    if paper then assert(pipes.level(id)==level) end
  end
  love.draw,game.driverSpeed=draw,speed
  if paper then pipes.setLevel(id,original) end
  print("PASS paper_perf")
end
