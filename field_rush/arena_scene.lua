-- A temporary field plane, scoped exactly like the field actor hook. Native
-- map objects, camera panning, streaming and script coordinates stay untouched.
local Tiles=...
local View=require("src.core.game3.field_view")
local Sprites=require("src.core.game3.ow_sprites")
local g=love.graphics
local Scene={}
local function behind(a,b)
  local x,y=a.sortY or a.y,b.sortY or b.y
  if x==y then return a.i<b.i end
  return x<y
end
local function render(s,width,height,opts)
  local stage,cam=s.ground,s.lastCamera
  local x,y=cam.x,cam.y
  s.paintCamera={x=x,y=y}
  if not (opts and opts.actorsOnly) then Tiles.draw(s,x,y,width,height) end
  if opts and opts.skipActors then return end
  local list={}
  local function add(body)
    if not body then return end
    local npc=body.npc
    local gid
    if npc then gid=npc.graphicsId or npc.def and (npc.def.graphicsId or npc.def.graphics)
    else gid=Sprites.playerGraphicsId(s.game,{}) end
    list[#list+1]={kind=npc and "npc" or "player",i=#list+1,x=body.x-8,y=body.y-8,
      facing=npc and "left" or s.wildIntro and s.wildIntro.hook and "down" or "right",
      eventObject=npc,graphicsId=gid,walkPhase=0}
  end
  add(stage.trainer);add(stage.rival);add(stage.partner)
  s.frame.collectActors(list)
  table.sort(list,behind)
  for _,actor in ipairs(list) do
    g.setColor(1,1,1,1)
    if actor.draw then actor:draw(x,y)
    elseif actor.graphicsId then
      Sprites.draw(actor.graphicsId,actor.x,actor.y,x,y,actor.facing,actor.walkPhase,
        actor.stepFlip,{fishing=actor.fishing,fishFrame=actor.fishFrame})
    end
  end
  if s.frame.fieldEffect and g.getCanvas() then
    s.frame.fieldEffect(width,height,false,s.frame.fieldEffectState)
  end
end

function Scene.transition(s)
  local p=s.returnPan
  if not p then return false,math.max(0,1-s.age/.26) end
  local t=p.age/p.duration
  return (not p.toActor and t>=.5) or (p.toActor and t<.5),1-math.abs(2*t-1)
end

function Scene.attach(s)
  local prior=View.draw
  s.arenaScene=Scene
  local t=s.ground.layout
  local decals
  if t.leader or t.theme=="industrial" or t.theme=="indoor" or t.theme=="underwater" then
    s.courtMarkings=function(_,cx,cy)
      decals=decals or Tiles.decals(t)
      g.push("all")
      g.translate(-cx,-cy)
      g.setBlendMode("alpha","premultiplied")
      g.setColor(1,1,1,1)
      g.draw(decals)
      g.setBlendMode("alpha","alphamultiply")
      if t.theme=="underwater" then Tiles.ripples(s,0,0,s.world.w,s.world.h) end
      Tiles.pads(t,s.world.time)
      g.pop()
    end
  end
  local function draw(game,width,height,opts)
    if game~=s.game or not s.frame or s.failed or s.closed or s.evolving or s.returnedToField and not s.returnPan
      or opts and opts.prepareOnly then return prior(game,width,height,opts) end
    local field,opacity=Scene.transition(s)
    width,height=width or 240,height or 160
    if field then prior(game,width,height,opts)
    else
      local depth=g.getStackDepth()
      g.push("all")
      local ok,err=pcall(render,s,width,height,opts)
      while g.getStackDepth()>depth do g.pop() end
      if not ok then s.failed=tostring(err);return prior(game,width,height,opts) end
    end
    if opacity>0 then
      g.setColor(.05,.07,.12,opacity);g.rectangle("fill",0,0,width,height);g.setColor(1,1,1,1)
    end
  end
  View.draw=draw
  s.detach=function()
    if View.draw==draw then View.draw=prior end
    if decals then decals:release();decals=nil end
    if s.floorCanvas then s.floorCanvas:release();s.floorCanvas=nil end
  end
end
return Scene
