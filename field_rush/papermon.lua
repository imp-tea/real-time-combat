-- Papermon Battle Views v1 draws the unoccupied map. It also supplies
-- the exact projection of a cell's feet and the scale at that depth.
-- Keep all positions in RTC pixels until draw time. No simulation or
-- player coordinates are changed by this camera.
local newDepth=...
local g=love.graphics
local Sprites=require("src.core.game3.ow_sprites")
local Player=require("src.core.game3.player")
local Paper={}
Paper.__index=Paper

local function mix(a,b,t)return a+(b-a)*t end
local function camera(self,s,ctx)
  local a,b=s.world.actors[1],s.world.actors[2]
  local stage=s.ground
  local aspect=ctx.width/ctx.height
  local dx,dy=(b.x-a.x)/16,(b.y-a.y)/16
  -- Centre just above the fighters' feet. Widen the view when they
  -- separate, but stay near the controlled fighter at extreme distances.
  local tall=math.min(14,math.max(8,(math.abs(dx)+5)/aspect,math.abs(dy)*.8+5))
  if stage.rival then
    -- Leave room for the retreat and the throw between the two HUD panels.
    local span=math.abs(stage.rival.x-stage.trainer.x)/16+1.5
    tall=math.max(tall,math.min(12.5,span/(aspect*.45)))
  end
  local function follow(d,r)return math.max(-r,math.min(r,d*.5)) end
  local x=(stage.ox+a.x-8)/16+follow(dx,tall*aspect*.32)
  local y=(stage.oy+a.y-8)/16+follow(dy,tall*.34)-.7
  local age=s.age
  local t=self.age and 1-math.exp(-9*math.max(0,age-self.age)) or 1
  self.age=age
  self.x=mix(self.x or x,x,t)
  self.y=mix(self.y or y,y,t)
  self.tall=mix(self.tall or tall,tall,t)
  local p=s.returnPan
  local blend=math.min(1,age/.45)
  if p then blend=p.toActor and p.age/p.duration or 1-p.age/p.duration end
  blend=blend*blend*(3-2*blend)
  local height=math.max(ctx.vh,ctx.vw/aspect)/16
  return mix(Player.px/16,self.x,blend),mix(Player.py/16-.05,self.y,blend),
    mix(height,self.tall,blend),math.rad(mix(49,46,blend)),math.rad(mix(16.18,29,blend))
end

-- One reusable map-space texture for floor decals, targeting guides
-- and the full-field particle pass. Sample the same terrain surface as
-- the fighters instead of scaling all effects around a single point.
local function grid(self,cols,rows)
  local layer=g.newCanvas(cols*16,rows*16,{dpiscale=1})
  self.layer=layer
  layer:setFilter("nearest","nearest")
  -- The third component carries projected tile size for depth testing.
  local format={{"VertexPosition","float",3},{"VertexTexCoord","float",2}}
  local mesh=g.newMesh(format,(cols+1)*(rows+1),"triangles","stream")
  self.mesh=mesh
  local indices={}
  for j=0,rows-1 do
    for i=1,cols do
      local a=j*(cols+1)+i
      local b=a+cols+1
      local k=#indices
      indices[k+1],indices[k+2],indices[k+3]=a,b,a+1
      indices[k+4],indices[k+5],indices[k+6]=a+1,b,b+1
    end
  end
  mesh:setVertexMap(indices)
  mesh:setTexture(layer)
  self.cols,self.rows=cols,rows
end
local function projectGrid(self,x,y,tall,pitch,fov)
  if not self.mesh then grid(self,math.ceil(20*self.width/self.height)+2,32) end
  -- The ground is static during RTC. Reuse the projection when the
  -- fighters stop moving, including pauses and the reward sequence.
  local last=self.projection
  if last and x==last.x and y==last.y and tall==last.tall and pitch==last.pitch and fov==last.fov then return end
  self.projection={x=x,y=y,tall=tall,pitch=pitch,fov=fov}
  local left,top=math.floor(x-self.cols/2),math.floor(y-self.rows/2)
  self.plane={x=left*16+8,y=top*16+8,width=self.cols*16,height=self.rows*16}
  local n=1
  for j=0,self.rows do
    for i=0,self.cols do
      local u,v,unit=self.api.project(left+i,top+j)
      self.mesh:setVertex(n,u*self.width,v*self.height,unit,i/self.cols,j/self.rows)
      n=n+1
    end
  end
end

local function plane(self,list,bias)
  if #list==0 then return end
  g.setCanvas(self.layer)
  g.clear(0,0,0,0)
  g.setBlendMode("alpha","alphamultiply")
  for _,a in ipairs(list) do a:draw(self.plane.x,self.plane.y) end
  g.setCanvas(self.canvas)
  g.setColor(1,1,1,1)
  g.setBlendMode("alpha","premultiplied")
  if bias and self.depth.active then self.depth:paint(self.mesh,0,0,bias) else g.draw(self.mesh) end
  g.setBlendMode("alpha","alphamultiply")
end

local function behind(a,b)
  local ay,by=a.sortY or a.y,b.sortY or b.y
  if ay==by then return a.i<b.i end
  return ay<by
end

local function upright(self,a)
  local u,v,unit=self.api.project(a.x/16,a.y/16)
  local scale=unit*self.height/16
  local depth=self.depth
  -- Compose the entire pose first so hit tints, status effects and
  -- shadows keep their own shaders. Labels stay above the scenery.
  local masked=depth.active and (a.combatant or not a.draw)
  g.push("all")
  if masked then
    g.setCanvas(depth.body)
    g.clear(0,0,0,0)
  end
  g.translate(u*self.width,v*self.height)
  g.scale(scale)
  g.setColor(1,1,1,1)
  if a.draw then
    a:draw(a.x+8,a.y+8)
  else
    g.setColor(.07,.11,.12,.32)
    g.ellipse("fill",0,0,6,2)
    Sprites.draw(a.graphicsId,-8,-16,0,0,a.facing,a.walkPhase,a.stepFlip)
  end
  g.pop()
  if masked then
    g.setBlendMode("alpha","premultiplied")
    depth:paint(depth.body,v,unit,a.combatant and .36 or 0)
    g.setBlendMode("alpha","alphamultiply")
  end
end

function Paper:draw(s,ctx)
  local x,y,tall,pitch,fov=camera(self,s,ctx)
  local scene,depth,clip=self.depth:view(self.api,x,y,tall,pitch,fov)
  if not scene then return end
  local w,h=scene:getDimensions()
  if not self.canvas or self.width~=w or self.height~=h then
    self:close()
    self.width,self.height=w,h
    self.canvas=g.newCanvas(w,h,{dpiscale=1})
  end
  self.depth:begin(depth,clip,w,h,tall,pitch,fov)
  g.setCanvas(self.canvas)
  g.origin()
  g.setShader()
  g.setScissor()
  g.setDepthMode()
  g.setMeshCullMode("none")
  g.setBlendMode("replace","premultiplied")
  g.setColor(1,1,1,1)
  g.draw(scene)
  g.setBlendMode("alpha","alphamultiply")
  local stage=s.ground
  local list={{kind="player",i=1,x=Player.px,y=Player.py,
    graphicsId=Sprites.playerGraphicsId(s.game,{}),facing=Player.facing,walkPhase=0}}
  if stage.rival then
    local npc=stage.rival.npc
    list[2]={kind="npc",i=2,eventObject=npc,x=npc.px,y=npc.py,
      graphicsId=npc.graphicsId or npc.def.graphicsId or npc.def.graphics,facing=npc.facing,walkPhase=0}
  end
  local function project(px,py)
    local u,v,size=self.api.project((px+stage.ox-8)/16,(py+stage.oy-8)/16)
    return u*w,v*h,size*h/16
  end
  projectGrid(self,x,y,tall,pitch,fov)
  s.paintCamera={paper=true,depth=self.depth.active,x=x,y=y,width=w,height=h,tall=tall,plane=self.plane}
  s.frame.collectActors(list,project)
  local floor,guides,figures,over,weather={},{},{},{}
  for _,a in ipairs(list) do
    if a.kind=="attack_indicator" or a.kind=="aim_indicator" then
      guides[#guides+1]=a
    elseif a.kind=="combat_ground"
        or a.kind=="combat_vfx" and (a.subpriority or 0)>=512 then
      floor[#floor+1]=a
    elseif a.kind=="combat_vfx" then over[#over+1]=a
    elseif a.weather then weather=a
    else figures[#figures+1]=a end
  end
  -- Lift decals slightly above the surface and allow sparks to clear
  -- short grass. Keep aiming cues readable under a canopy.
  plane(self,floor,.2)
  plane(self,guides)
  table.sort(figures,behind)
  for _,a in ipairs(figures) do upright(self,a) end
  plane(self,over,.8)
  self.depth:finish()
  if weather then
    g.push("all")
    g.scale(w/s.fieldCanvas.width,h/s.fieldCanvas.height)
    weather:draw(weather.x+8,weather.y+8)
    g.pop()
  end
  if s.frame.fieldEffect then s.frame.fieldEffect(w,h,false,s.frame.fieldEffectState) end
  return self.canvas
end

function Paper:close()
  self.projection=nil
  self.depth:close()
  if self.mesh then self.mesh:release();self.mesh=nil end
  if self.layer then self.layer:release();self.layer=nil end
  if self.canvas then self.canvas:release();self.canvas=nil end
end

return function(api,version)
  return setmetatable({api=api,depth=newDepth(version)},Paper)
end
