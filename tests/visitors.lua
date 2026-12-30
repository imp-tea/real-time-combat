-- Vivid Worlds + Papermon on Route 8. Follow with a reserve, meet a
-- visible opponent, then bring the companion into the same battle.
return function(game,U,out)
  local v=assert(game.mods.exports.wilds_of_hoenn)
  assert(game.mods.exports.papermon.battle)
  local follower=require("src.world.game3.Follower")
  local effects=require("src.core.game3.field_effects")
  local session,dir=game.session,os.getenv("RTB_OUT")
  local manager=v.spawnManager
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  assert(v.companion:set(session.party[2],"follow"))
  v.followerAdapter:resetDisplay()
  U.wait(90)
  local buddy=assert(follower.current())
  assert(v.followerAdapter.mon==session.party[2] and follower.actor())
  buddy.px,buddy.py,buddy.cellX,buddy.cellY,buddy.facing=36*16,5*16,36,5,"right"
  manager:clearAll()
  local function spawn(id,x,y)
    local ok,e=manager:_place("land",{x=x,y=y},manager:encounterFor(id,45),true,true)
    assert(ok)
    e.facing="down"
    return e
  end
  local first,second,enemy=spawn(25,38,3),spawn(43,42,3),spawn(7,37,5)
  local function shot(name) assert(U.still(game,dir.."/"..name..".png")) end
  shot("field")

  -- Exercise both field callback styles, including a scaled panel.
  local collect,probe=effects.collectActors
  local function point(a,cx,cy,k)
    local x,y=love.graphics.transformPoint(a.x+8-cx,a.y+16-cy)
    local x1=love.graphics.transformPoint(a.x+9-cx,a.y+16-cy)
    local u,v,tile=out.active.paintCamera.project(a.x/16,a.y/16)
    local width,height=love.graphics.getCanvas():getDimensions()
    a.correct=math.abs(x-u*width)<.01 and math.abs(y-v*height)<.01 and math.abs(x1-x-k*tile*height/16)<.01
  end
  local direct={kind="custom",i=710,x=624,y=80,draw=function(a,cx,cy) point(a,cx,cy,1) end}
  local panel={kind="custom",i=711,x=640,y=80}
  panel.renderer={drawSize=function() return 72,64,.75 end,
    draw=function(_,x,y,cx,cy) point(panel,cx,cy,.75) end}
  effects.collectActors=function(list,...)
    collect(list,...)
    if probe then list[#list+1]=direct;list[#list+1]=panel end
  end
  local hook=effects.collectActors
  assert(v.battleTrigger:meet(enemy,37,5))
  for _=1,120 do if out.active then break end;U.wait(1) end
  local s=assert(out.active)
  for _=1,300 do
    if s.world.time>0 then break end
    if s.introPrompt then game:keypressed("z");U.wait(3);game:keyreleased("z");U.wait(3)
    else U.wait(2) end
  end
  local w,stage=s.world,s.ground
  local a,b=unpack(w.actors)
  assert(w.time>0 and #w.actors==2 and s.foes[1].personality==enemy.personality)
  a.x,a.y=38.75*16-stage.ox,5.5*16-stage.oy
  b.x,b.y=41.5*16-stage.ox,5.5*16-stage.oy
  s.age=s.age+5

  local function inspect(name,reserve)
    local render=s.frame.collectActors
    local seen
    s.frame.collectActors=function(list,...)
      seen={}
      for _,part in ipairs(list) do
        if part.kind=="field_actor" then
          local a=part.source
          if a.kind=="wild_mon" then
            assert(not seen[a.i] and a.i~=enemy.id,"duplicated wild")
            seen[a.i]=a.renderer
          elseif a.kind=="follower" then
            assert(not seen.buddy)
            seen.buddy=a.real or a.renderer
          elseif a.kind=="ow_wild_emote" then
            assert(a.x~=enemy.px or a.y~=enemy.py,"orphaned encounter emote")
            if a.x==first.px and a.y==first.py then seen.mark=true end
          end
        end
      end
      return render(list,...)
    end
    shot(name)
    s.frame.collectActors=render
    assert(seen[first.id]==first.renderer and seen[second.id]==second.renderer)
    assert(seen.buddy==(reserve and v.followerAdapter.renderer or nil),"wrong follower visibility")
    assert(s.paintCamera.paper and s.paintCamera.depth and not s.failed)
    -- Flat combat uses the same providers and suppression rules.
    local flat={follower.actor()}
    effects.collectActors(flat,s.fieldCanvas.x,s.fieldCanvas.y)
    local found=false
    for _,part in ipairs(flat) do
      if part.kind=="follower" then found=true end
      assert(part.kind~="wild_mon" or part.i~=enemy.id)
    end
    assert(found==reserve)
    return seen
  end
  probe=true
  first.react,enemy.react={emote="?",emoteAge=6},{emote="!",emoteAge=6}
  assert(inspect("visitors",true).mark,"missing bystander's emote")
  assert(direct.correct and panel.correct and direct.i==710 and panel.i==711)
  first.react,enemy.react,probe=nil,nil,false
  local function clear(x,y)
    return stage.passable[(y-stage.oy/16)*stage.columns+x-stage.ox/16]
  end
  assert(clear(36,5) and clear(38,3) and clear(42,3),"passable field sprites became walls")
  local before=w.beforeActorStep
  local frame
  w.beforeActorStep=function(actor,input,dt)
    for k in pairs(input) do input[k]=nil end
    local target=actor==b and w.actors[1] or b
    input.aimx,input.aimy=target.x,target.y
    if frame==32 and actor==a then input.attack=a.moves[1] end
    if frame==240 and actor==b then input.attack=b.moves[4] end
    if frame==315 and actor~=b then input.attack=actor.moves[1] end
    before(actor,input,dt)
  end
  for i=1,390 do
    frame=i
    if i==105 then game:keypressed("tab") end
    if i==107 then game:keyreleased("tab") end
    U.wait(1)
    if i==58 then inspect("reserve",true) end
    if i==181 then assert(s.transfer.mode=="send");inspect("joining",false) end
    if i==334 then assert(s.index==2 and not s.transfer);inspect("active",false) end
  end
  w.beforeActorStep=before
  s.finish("run");U.wait(100)
  assert(not out.active and effects.collectActors==hook and not v.battleTrigger:isPending())
  effects.collectActors=collect
  assert(not manager:get(enemy.id) and manager:get(first.id)==first and manager:get(second.id)==second)
  assert(follower.actor() and v.followerAdapter.mon==session.party[2])
  shot("after")
  print("PASS Vivid Worlds reserve, wilds, custom actors and switch")
end
