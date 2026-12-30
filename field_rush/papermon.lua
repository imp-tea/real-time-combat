-- Papermon Battle Views v1 draws the unoccupied map. It also supplies
-- the exact projection of a cell's feet and the scale at that depth.
-- Keep all positions in RTC pixels until draw time. No simulation or
-- player coordinates are changed by this camera.
local newDepth,flames=...
local g=love.graphics
local Sprites=require("src.core.game3.ow_sprites")
local Effects=require("src.core.game3.field_effects")
local Surf=require("src.core.game3.surf_bob")
local Player=require("src.core.game3.player")
local View=require("src.core.game3.field_view")
local Objects=require("src.core.game3.objects")
local Ghosts=require("src.core.game3.ghosts")
local Script=require("src.core.game3.scripting.space")
local Follower=require("src.world.game3.Follower")
local Fence=require("src.render.GraphicsFence")
local Paper={}
Paper.__index=Paper

local function mix(a,b,t)return a+(b-a)*t end
local function camera(self,s,ctx)
  local a=s.world.actors[1]
  local stage=s.ground
  local aspect=ctx.width/ctx.height
  local left,right,top,bottom=a.x,a.x,a.y,a.y
  local function include(b)
    left,right=math.min(left,b.x),math.max(right,b.x)
    top,bottom=math.min(top,b.y),math.max(bottom,b.y)
  end
  -- Frame the landings before the first throw. Once play starts,
  -- recalled fighters should no longer hold the camera open.
  local others=0
  for i=2,#s.world.actors do
    local b=s.world.actors[i]
    if s.world.time==0 or not b.withdrawn then include(b);others=others+1 end
  end
  -- Widen for wild packs and Rocket reinforcements, then tighten
  -- again as active opponents drop out.
  local group=s.double or others>1
  local indoor=stage.layout or stage.tiles[1].def.mapType==8
  if s.world.time==0 and (s.double or indoor and stage.rival) then
    include(stage.trainer);include(stage.rival)
    if stage.partner then include(stage.partner) end
  elseif s.rocket and s.transfer then
    include(s.transfer.trainer)
  end
  local dx,dy=(right-left)/16,(bottom-top)/16
  -- S.S. Anne cabins are only six tiles wide. Keep the full opening
  -- framing for both throws, then ease in when the fighters are close.
  local cabin=stage.columns<=8 and not group and s.world.time>0
  local tall=cabin and math.max(6.5,(dx+4)/aspect,dy+3.5)
    or math.min(14,math.max(8,(dx+5)/aspect,dy*.8+5))
  if group then
    -- The near edge expands in perspective. Reserve extra width there,
    -- and keep the trainers between the portraits during the opening.
    local width=s.world.time==0 and .47 or .78
    tall=math.min(17,math.max(10,(dx+1.25)/(aspect*width)+dy*.18,dy*1.15+3))
  elseif stage.rival and not cabin then
    -- Leave room for the retreat and the throw between the two HUD panels.
    local span=math.abs(stage.rival.x-stage.trainer.x)/16+1.5
    tall=math.max(tall,math.min(12.5,span/(aspect*.45)))
  end
  if stage.layout then tall=math.max(11.5,tall) end
  -- Large stationary flyers can extend three tiles above their feet.
  if s.legendary then
    local minimum=s.session.map=="FR_NAVEL_ROCK_SUMMIT" and 12 or 10
    tall=math.max(tall,minimum,math.min(14,dy+5))
  end
  -- Clamp the centre to keep the controlled fighter in frame even
  -- when the farthest pair exceeds the maximum zoom.
  local function follow(origin,lo,hi,limit)
    return math.max(-limit,math.min(limit,((lo+hi)/2-origin)/16))
  end
  local x=(stage.ox+a.x-8)/16+follow(a.x,left,right,tall*aspect*.32)
  local y=(stage.oy+a.y-8)/16+follow(a.y,top,bottom,tall*.34)-(indoor and .4 or .7)
  -- The second arena trainer stands farther out than the first.
  -- Keep both throws clear of the lower right portrait.
  if stage.layout and stage.partner and s.world.time==0 then x=x+1.25 end
  if s.legendary then y=y-.45 end
  if group then y=y+math.max(0,math.min(1.5,(dy-5)*.15)) end
  -- In darkness frame the lead first. The light circle is fixed in screen
  -- pixels, so a wide camera centred between distant actors can hide both.
  if View.flashRadius() then
    tall=math.max(tall,12)
    x=(stage.ox+a.x-8)/16
    y=(stage.oy+a.y-8)/16-.45
  end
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
  if stage.layout then blend=1 end
  local height=math.max(ctx.vh,ctx.vw/aspect)/16
  if self.level==3 then
    -- Use an almost parallel lens. The tiny nonzero perspective term
    -- retains the depth information encoded in projected tile sizes.
    local slope=48.68
    local start=Player.py/16-.05-.054*height/math.sin(math.rad(slope))
    return mix(Player.px/16,self.x,blend),mix(start,self.y,blend),
      mix(height,self.tall,blend),math.rad(mix(slope,self.pitch,blend)),math.rad(.1)
  end
  return mix(Player.px/16,self.x,blend),mix(Player.py/16-.05,self.y,blend),
    mix(height,self.tall,blend),math.rad(mix(49,self.pitch,blend)),math.rad(mix(16.18,29,blend))
end

-- Share one map-space texture between decals, guides and particles.
-- Sample every tile on level ground, every four pixels at a change in
-- height and every pixel beside a cliff. Rebuild only on tile crossings.
local function terrain(self,left,top,y,pitch)
  local cols,rows=self.cols,self.rows
  local sin,cos=math.sin(pitch),math.cos(pitch)
  local points,lookup,heights,indices={},{},{},{}
  local function vertex(i,j)
    local key=j*16*(cols*16+1)+i*16
    if lookup[key] then return lookup[key] end
    local n=#points+1
    local _,v,tile=self.project(left+i,top+j)
    -- Undo screen Y = (forward * sin - elevation * cos) * tile.
    heights[n]=((top+j-y)*sin-(v-.5)/tile)/cos
    points[n]={i,j}
    lookup[key]=n
    return n
  end
  local function triangle(a,b,c)
    local x,y,z=heights[a],heights[b],heights[c]
    -- Don't stretch a decal over a vertical face between two treads.
    if math.max(x,y,z)-math.min(x,y,z)>.2 then return end
    local k=#indices
    indices[k+1],indices[k+2],indices[k+3]=a,b,c
  end
  local function patch(i,j,d)
    local a,b=vertex(i,j),vertex(i+d,j)
    local c,e=vertex(i,j+d),vertex(i+d,j+d)
    local x,y,z,w=heights[a],heights[b],heights[c],heights[e]
    local rise=math.max(x,y,z,w)-math.min(x,y,z,w)
    if d==1 and rise>.05 or d==.25 and rise>.2 then
      local step=d/4
      for r=0,3 do
        for q=0,3 do patch(i+q*step,j+r*step,step) end
      end
    else
      triangle(a,c,b);triangle(b,c,e)
    end
  end
  for j=0,rows-1 do
    for i=0,cols-1 do patch(i,j,1) end
  end
  if not self.mesh or self.mesh:getVertexCount()<#points then
    if self.mesh then self.mesh:release() end
    local format={{"VertexPosition","float",3},{"VertexTexCoord","float",2}}
    self.mesh=g.newMesh(format,math.ceil(#points*1.25),"triangles","stream")
    self.mesh:setTexture(self.layer)
  end
  self.mesh:setVertexMap(indices)
  self.points=points
  self.plane={x=left*16+8,y=top*16+8,width=cols*16,height=rows*16}
end
local function projectGrid(self,x,y,tall,pitch,fov)
  if not self.layer then
    self.cols,self.rows=math.ceil(20*self.width/self.height)+2,32
    self.layer=g.newCanvas(self.cols*16,self.rows*16,{dpiscale=1})
    self.layer:setFilter("nearest","nearest")
  end
  local last=self.projection
  if last and x==last.x and y==last.y and tall==last.tall and pitch==last.pitch and fov==last.fov then return end
  self.projection={x=x,y=y,tall=tall,pitch=pitch,fov=fov}
  local left,top=math.floor(x-self.cols/2),math.floor(y-self.rows/2)
  if not self.mesh or self.plane.x~=left*16+8 or self.plane.y~=top*16+8 then
    terrain(self,left,top,y,pitch)
  end
  for n,point in ipairs(self.points) do
    local i,j=point[1],point[2]
    local u,v,unit=self.project(left+i,top+j)
    self.mesh:setVertex(n,u*self.width,v*self.height,unit,i/self.cols,j/self.rows)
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

-- Project both ends of a continuous attack at its launch height.
-- Stretch along the ray only, keeping the width of its original artwork.
local function ray(self,a)
  local length=math.sqrt(a.rayX^2+a.rayY^2)
  if length<1 then return end
  local function endpoint(px,py,feet)
    local lift=(feet-py)/16
    if not a.endFoot then return self.project(px/16,feet/16,lift) end
    -- Tethers attach to upright sprites. The emitter offset keeps its
    -- full height even when the camera looks almost straight down.
    local u,v,size=self.project(px/16,feet/16)
    return u,v-lift*size,size
  end
  local x,y,unit=endpoint(a.x,a.y,a.footY)
  local u,v,last=endpoint(a.x+a.rayX,a.y+a.rayY,a.endFoot or a.footY+a.rayY)
  local dx,dy=(u-x)*self.width,(v-y)*self.height
  local span=dx*dx+dy*dy
  if span<1 then return end
  g.translate(x*self.width,y*self.height)
  g.rotate(math.atan2(dy,dx))
  g.scale(math.sqrt(span)/length,(unit+last)*self.height/32)
  g.rotate(-math.atan2(a.rayY,a.rayX))
  a:draw(a.x+8,a.y+8)
  return {x*self.width,y*self.height,dx/span,dy/span},unit,last
end

-- Rasterize placed cover at the same 16 pixels per tile as the fighters.
-- Leave room above the base for falling stones and below it for the timer.
local function obstacle(self,a,v,unit)
  if not self.cover then
    self.cover=g.newCanvas(64,64,{dpiscale=1,msaa=0})
    self.cover:setFilter("nearest","nearest")
  end
  local x,y=32,48
  g.push("all")
  g.setCanvas(self.cover)
  g.origin()
  g.clear(0,0,0,0)
  a:draw(a.x+8-x,a.y+8-y)
  g.pop()
  g.setBlendMode("alpha","premultiplied")
  g.translate(-x,-y)
  if self.depth.active then self.depth:paint(self.cover,v,unit,0) else g.draw(self.cover) end
end

-- Freeze each map's native poses as its collision becomes available.
-- Keep one sprite per object even when a step reserves two tiles.
local function bystanders(self,stage,list)
  for i,p in ipairs(stage.tiles) do
    if not p.cover and not self.seen[p] then
      self.seen[p]=true
      local objects=i==1 and Objects.forDraw() or Ghosts.forDraw(p.id)
      for _,npc in ipairs(objects or {}) do
        if not (stage.rival and npc==stage.rival.npc or stage.partner and npc==stage.partner.npc) then
          local gid=npc.graphicsId or npc.def and Script.resolveObjectGraphicsId(npc.def)
          if gid then
            local bow=npc.bowFrames or 0
            self.people[#self.people+1]={kind="npc",eventObject=npc,graphicsId=gid,
              x=p.ox*16+(npc.px or npc.cellX*16)+(npc.raiseX or 0),
              y=p.oy*16+(npc.py or npc.cellY*16)+(npc.raiseY or 0),
              facing=npc.facing,walkPhase=Objects.walkPhase(npc),stepFlip=npc.stepFlip,
              pose={frame=npc.customFrame,alpha=Objects.fadeAlpha(npc),bow=npc.raiseHand or bow>8 and bow<=40}}
          end
        end
      end
    end
  end
  -- Avoid streaming distant sprites. Near the screen edge, check the
  -- actual sprite bounds before spending a depth pass on a figure.
  for _,a in ipairs(self.people) do
    local u,v,size=self.project(a.x/16,a.y/16)
    local width=size*self.height/self.width
    local nearby=math.abs(u-.5)<=.5+4*width and math.abs(v-.5)<=.5+4*size
    local spr=nearby and Sprites.getDraw(a.graphicsId)
    if spr then
      local dx=(spr.width/2+math.abs(spr.drawOffX or 0))*width/16
      local feet=v+(spr.drawOffY or 0)*size/16
      if u>=-dx and u<=1+dx and feet>=0 and feet<=1+spr.height*size/16 then
        a.i=#list+1
        list[a.i]=a
      end
    end
  end
end

-- Use the same two entry points as the field view. Providers reuse their
-- records (including spawn IDs), so only sort and annotate our own copies.
local function visitors(self,s,list,x,y)
  local field={Follower.actor()}
  s.fieldActors(field,(x+.5)*16-s.fieldCanvas.width/2,(y+.5)*16-s.fieldCanvas.height/2)
  for _,a in ipairs(field) do
    -- Papermon already supplies the grass, shadows and water surface.
    local native=type(a.kind)=="string" and a.kind:match("^field_effect_")
    if not native and (a.renderer or a.draw) and type(a.x)=="number" and type(a.y)=="number" then
      local u,v,size=self.project(a.x/16,a.y/16)
      local w,h,k=48,48,1
      if a.renderer and a.renderer.drawSize and not a.draw then
        local ok,bw,bh,scale=pcall(a.renderer.drawSize,a.renderer,a.facing)
        if ok and tonumber(bw) and tonumber(bh) then
          w,h=math.max(w,tonumber(bw)),math.max(h,tonumber(bh))
          k=math.max(.25,math.min(4,tonumber(scale) or 1))
        end
      end
      local pixel=size*k/16
      local dx=w*.5*pixel*self.height/self.width
      if u>=-dx and u<=1+dx and v>=-pixel*16 and v<=1+h*pixel then
        list[#list+1]={kind="field_actor",i=#list+1,x=a.x,y=a.y,sortY=a.sortY,source=a,scale=k}
      end
    end
  end
end

local function drawVisitor(a)
  local src=a.source
  -- Field callbacks expect the top left of a tile. The projection is
  -- centred on its bottom edge, including for oversized sprite sheets.
  local cx,cy=a.x+8,a.y+16
  g.scale(a.scale)
  if src.kind=="follower" or src.kind=="wild_mon" then
    local r=src.real or src.renderer
    if r and (r.recall or 1)>=1 and (r.alpha or 1)>0 then
      g.setColor(.07,.11,.12,.28*(r.alpha or 1))
      g.ellipse("fill",0,0,6,2)
      g.setColor(1,1,1,1)
    end
  end
  if src.draw then src:draw(cx,cy)
  else src.renderer:draw(a.x,a.y,cx,cy,src.facing,src.walkPhase or 0,false) end
end

local function upright(self,a)
  local foot=a.footY or a.y
  local u,v,unit=self.project(a.x/16,foot/16)
  local scale=unit*self.height/16
  local depth=self.depth
  -- Compose the entire pose first so hit tints, status effects and
  -- shadows keep their own shaders. Labels stay above the scenery.
  local masked=depth.active and (a.combatant or a.footY or a.trail or not a.draw)
  g.push("all")
  if masked then
    g.setCanvas(depth.body)
    g.clear(0,0,0,0)
  end
  g.setColor(1,1,1,1)
  local axis,first,last
  if a.rayX then axis,first,last=ray(self,a) end
  if not axis then
    g.translate(u*self.width,v*self.height)
    g.scale(scale)
    if a.obstacle then
      obstacle(self,a,v,unit)
    elseif a.kind=="field_actor" then
      local ok,err=pcall(Fence.call,drawVisitor,a)
      if not ok and not self.warned then
        self.warned=true
        self.mod.log:warn("Papermon field actor: "..tostring(err))
      end
    elseif a.draw then
      a:draw(a.x+8,foot+8)
    else
      local dx,dy=a.fishX or 0,a.fishY or 0
      if a.surfing then
        local step=Effects._surfBob and Surf.animCmdIndex(Effects._surfBob) or 0
        Effects.drawSurfBlob(-16,-24+Effects.surfBlobY2(),a.facing,step)
        dy=dy+Effects.surfPlayerY2()
      else
        g.setColor(.07,.11,.12,.32)
        g.ellipse("fill",0,0,6,2)
      end
      Sprites.draw(a.graphicsId,dx-8,dy-16,0,0,a.facing,a.walkPhase,a.stepFlip,a.fishing and a or a.pose)
    end
  end
  g.pop()
  if masked and (not a.trail or #a.trail>0) then
    g.setBlendMode("alpha","premultiplied")
    depth:paint(depth.body,v,first or unit,a.combatant and .36 or 0,axis,last,a.trail)
    g.setBlendMode("alpha","alphamultiply")
  end
end

-- Ground flames and airborne spray share a streaming colour mesh. Each
-- rectangle has its own projected depth, with one draw per layer.
local function rectangles(self,boxes)
  if #boxes==0 then return end
  local n=#boxes*6
  if not self.colors or self.colors:getVertexCount()<n then
    if self.colors then self.colors:release() end
    local format={{"VertexPosition","float",3},{"VertexColor","byte",4}}
    self.colors=g.newMesh(format,math.max(384,n*2),"triangles","stream")
  end
  local mesh,index=self.colors,0
  for _,box in ipairs(boxes) do
    local x,y,z,w,h,r,g,b,a=unpack(box)
    mesh:setVertex(index+1,x,y,z,r,g,b,a)
    mesh:setVertex(index+2,x+w,y,z,r,g,b,a)
    mesh:setVertex(index+3,x,y+h,z,r,g,b,a)
    mesh:setVertex(index+4,x,y+h,z,r,g,b,a)
    mesh:setVertex(index+5,x+w,y,z,r,g,b,a)
    mesh:setVertex(index+6,x+w,y+h,z,r,g,b,a)
    index=index+6
  end
  mesh:setDrawRange(1,n)
  g.setColor(1,1,1,1)
  if self.depth.active then self.depth:paint(mesh,0,0,.08) else g.draw(mesh) end
end

function Paper:draw(s,ctx,draw,id)
  local stage=s.ground
  local fade
  if stage.layout then
    local returning
    returning,fade=s.arenaScene.transition(s)
    if returning then
      self.scene.ready=nil
      local field=draw(id,ctx)
      if not field then return end
      -- The field can be a cached frame. Fade a private copy only.
      if not self.canvas or fade<=0 then return field end
      g.setCanvas(self.canvas)
      g.origin()
      g.setShader()
      g.setScissor()
      g.setColor(1,1,1,1)
      g.setBlendMode("replace","premultiplied")
      g.draw(field,0,0,0,self.width/field:getWidth(),self.height/field:getHeight())
      g.setBlendMode("alpha","alphamultiply")
      g.setColor(.05,.07,.12,fade)
      g.rectangle("fill",0,0,self.width,self.height)
      return self.canvas
    end
  end
  local x,y,tall,pitch,fov=camera(self,s,ctx)
  -- Papermon keys streamed terrain by the width and height in tiles.
  -- Animating those dimensions rebuilds the map several times per pan.
  -- Hold the field footprint and crop in screen space, widening the lens
  -- so the inverse focal distance (and thus perspective) is unchanged.
  local span=tall
  if stage.layout and self.scene.streamed or not stage.layout and stage.tiles[1].def.mapType~=8 then
    local field=stage.layout and 14 or math.max(ctx.vh,ctx.vw/(ctx.width/ctx.height))/16
    if not self.span or self.field~=field then self.field,self.span=field,field end
    -- A wider fight can grow once per framing tier. Do not shrink the
    -- map as a fighter retreats, faints or moves back toward the lead.
    if tall>self.span then self.span=tall<=14 and 14 or math.max(17,tall) end
    span=self.span
  end
  local zoom=span/tall
  self.zoom=zoom
  local lens=zoom==1 and fov or 2*math.atan(math.tan(fov/2)*zoom)
  local sx,sy=x+self.dx,y+self.dy
  if self.scene and not self.scene:prepare(draw,id,ctx,sx,sy,span,pitch,lens) then return end
  local scene,depth,clip=self.depth:view(self.api,sx,sy,span,pitch,lens)
  if not scene then return end
  local w,h=scene:getDimensions()
  if not self.canvas or self.width~=w or self.height~=h then
    self:close()
    self.width,self.height=w,h
    self.canvas=g.newCanvas(w,h,{dpiscale=1})
  end
  self.depth:begin(depth,clip,w,h,tall,pitch,fov,zoom)
  g.setCanvas(self.canvas)
  g.origin()
  g.setShader()
  g.setScissor()
  g.setDepthMode()
  g.setMeshCullMode("none")
  g.setBlendMode("replace","premultiplied")
  g.setColor(1,1,1,1)
  g.draw(scene,w*.5,h*.5,0,zoom,zoom,w*.5,h*.5)
  g.setBlendMode("alpha","alphamultiply")
  local list={{kind="player",i=1,x=stage.layout and stage.trainer.x-8 or Player.px,
    y=stage.layout and stage.trainer.y-8 or Player.py,
    surfing=stage.surfing,graphicsId=Sprites.playerGraphicsId(s.game,{surfing=stage.surfing}),facing=stage.layout and "right" or Player.facing,walkPhase=0}}
  local function trainer(body)
    local npc,i=body.npc,#list+1
    list[i]={kind="npc",i=i,eventObject=npc,
      x=stage.layout and body.x-8 or npc.px,y=stage.layout and body.y-8 or npc.py,
      graphicsId=npc.graphicsId or npc.def.graphicsId or npc.def.graphics,facing=stage.layout and "left" or npc.facing,walkPhase=0}
  end
  if stage.rival then trainer(stage.rival) end
  if stage.partner then trainer(stage.partner) end
  if not stage.layout then
    bystanders(self,stage,list)
    visitors(self,s,list,x,y)
  end
  local function project(px,py,screenY)
    local x,y=(px+stage.ox-8)/16,(py+stage.oy-8)/16
    local u,v,size=self.project(x,y)
    if screenY then
      -- Projected tile size varies linearly up a screen-space vertical.
      -- Recover depth at the height of the arc above this point.
      local _,up,raised=self.project(x,y,1)
      if up~=v then size=mix(size,raised,(screenY/h-v)/(up-v)) end
    end
    return u*w,v*h,size*h/16
  end
  projectGrid(self,x,y,tall,pitch,fov)
  s.paintCamera={paper=true,project=self.project,span=span,depth=self.depth.active,x=x,y=y,width=w,height=h,tall=tall,plane=self.plane}
  local drops,fires={},{}
  local function drop(px,py,lift,r,alpha,body,tip)
    local u,v,size=self.project((px+stage.ox-8)/16,(py+stage.oy-8)/16,lift/16)
    local scale=size*h/16
    local side=(r+1)*scale
    drops[#drops+1]={u*w,v*h,size,side,side,body[1],body[2],body[3],alpha}
    drops[#drops+1]={u*w,v*h,size,r*scale,scale,tip[1],tip[2],tip[3],alpha}
  end
  local riseScale=2*math.tan(fov/2)*math.tan(pitch)/16
  local function fire(px,py)
    -- Surface art is already relative to the map-space canvas.
    local u,v,size=self.project((px+self.plane.x-8)/16,(py+self.plane.y-8)/16)
    local scale=size*h/16
    return function(x,y,width,height,r,g,b,a)
      local rise=py-y-height*.5
      local tile=size/(1-rise*size*riseScale)
      fires[#fires+1]={u*w+(x-px)*scale,v*h+(y-py)*scale,tile,width*scale,height*scale,r,g,b,a}
    end
  end
  s.frame.collectActors(list,project,drop,fire)
  local floor,guides,figures,over,weather={},{},{},{}
  if s.courtMarkings then floor[1]={draw=s.courtMarkings} end
  local rings,waves={},{}
  local back,front={},{}
  for _,a in ipairs(list) do
    if a.kind=="attack_indicator" or a.kind=="aim_indicator" then
      guides[#guides+1]=a
    elseif a.footY and a.kind=="combat_vfx" then
      local pass=(a.subpriority or 0)>=512 and back or front
      pass[#pass+1]=a
    elseif a.wave then waves[#waves+1]=a
    elseif a.kind=="combat_ground" and a.plume then
      rings[#rings+1]=a.plume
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
  for _,a in ipairs(waves) do self.depth:wave(self.canvas,self.mesh,self.plane,a) end
  rectangles(self,fires)
  for _,ring in ipairs(rings) do flames(self,stage,ring) end
  plane(self,guides)
  for _,a in ipairs(back) do upright(self,a) end
  table.sort(figures,behind)
  -- Keep the cast's place in the actor order. Adjacent waves can
  -- share one terrain pass, but a plume has its own continuous mesh.
  local batch={}
  for _,a in ipairs(figures) do
    if a.onTerrain then
      batch[#batch+1]=a
    else
      if #batch>0 then plane(self,batch,.25);batch={} end
      if a.plume then flames(self,stage,a.plume) else upright(self,a) end
    end
  end
  plane(self,batch,.25)
  for _,a in ipairs(front) do upright(self,a) end
  rectangles(self,drops)
  plane(self,over,.8)
  self.depth:finish()
  if weather then
    g.push("all")
    g.scale(w/s.fieldCanvas.width,h/s.fieldCanvas.height)
    weather:draw(weather.x+8,weather.y+8)
    g.pop()
  end
  if s.frame.fieldEffect then s.frame.fieldEffect(w,h,false,s.frame.fieldEffectState,h/(16*tall)) end
  -- Papermon masks its scenery before our pass. Apply the field light
  -- to the completed scene as well, keeping the HUD outside the mask.
  local radius=View.flashRadius()
  if radius then
    g.push("all")
    g.origin()
    g.setShader()
    g.setColor(0,0,0,1)
    g.scale(w/ctx.vw,h/ctx.vh)
    for _,span in ipairs(View.flashSpansFor(radius,ctx.vw,ctx.vh,math.floor(ctx.vw/2),math.floor(ctx.vh/2))) do
      if span.left>0 then g.rectangle("fill",0,span.y,span.left,span.height) end
      if span.right<ctx.vw then g.rectangle("fill",span.right,span.y,ctx.vw-span.right,span.height) end
    end
    g.pop()
  end
  if fade and fade>0 then
    g.setColor(.05,.07,.12,fade)
    g.rectangle("fill",0,0,w,h)
  end
  return self.canvas
end

function Paper:close()
  self.projection=nil
  self.depth:close()
  for n,mesh in pairs(self.fire) do mesh:release();self.fire[n]=nil end
  if self.mesh then self.mesh:release();self.mesh=nil end
  if self.layer then self.layer:release();self.layer=nil end
  if self.cover then self.cover:release();self.cover=nil end
  if self.colors then self.colors:release();self.colors=nil end
  if self.canvas then self.canvas:release();self.canvas=nil end
end

return function(api,version,mod,pitch,level,scene)
  local self=setmetatable({api=api,mod=mod,level=level,scene=scene,pitch=pitch,depth=newDepth(version),fire={},seen={},people={}},Paper)
  -- Actors, decals and effects stay at full output resolution.
  self.dx,self.dy=scene and scene.dx or 0,scene and scene.dy or 0
  self.project=function(x,y,lift)
    local u,v,size=api.project(x+self.dx,y+self.dy,lift)
    local z=self.zoom
    return .5+(u-.5)*z,.5+(v-.5)*z,size*z
  end
  return self
end
