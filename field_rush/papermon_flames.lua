-- The fire solver paints all sources of a cast into one square canvas.
-- Give the canvas its own continuous mesh. A missing terrain triangle at
-- a cliff must not tear a hole in the fire above it.
local g=love.graphics
local function grid(n)
  local indices={}
  for j=0,n-1 do
    for i=0,n-1 do
      local a=j*(n+1)+i+1
      local b,k=a+n+1,#indices
      indices[k+1],indices[k+2],indices[k+3]=a,b,a+1
      indices[k+4],indices[k+5],indices[k+6]=b,b+1,a+1
    end
  end
  local format={{"VertexPosition","float",3},{"VertexTexCoord","float",2}}
  local mesh=g.newMesh(format,(n+1)^2,"triangles","stream")
  mesh:setVertexMap(indices)
  return mesh
end

return function(view,stage,f)
  local span=f.frame:getWidth()
  local n=span/8
  local mesh=view.fire[n]
  if not mesh then mesh=grid(n);view.fire[n]=mesh end
  local cam=view.projection
  local sin,cos=math.sin(cam.pitch),math.cos(cam.pitch)
  local lens=2*math.tan(cam.fov/2)
  local points={}
  for _,p in pairs(f.inlets) do
    local foot=p.footY or p.groundY
    local x,y=(stage.ox+p.x-8)/16,(stage.oy+foot-8)/16
    local _,v,tile=view.api.project(x,y)
    -- Undo the perspective divide at the foot of each fuel source.
    points[#points+1]={x=p.x-f.frameX,y=p.y-f.frameY,foot=foot-f.frameY,
      level=((y-cam.y)*sin-(v-.5)/tile)/cos}
  end
  local left=(stage.ox+f.frameX-8)/16-cam.x
  local top=(stage.oy+f.frameY-8)/16-cam.y
  for j=0,n do
    for i=0,n do
      local x,y=8*i,8*j
      -- Blend nearby sources over roughly one tile. Rise in the artwork
      -- is vertical motion above those sources, not travel up the map.
      local total,level,foot=0,0,0
      for _,p in ipairs(points) do
        local dx,dy=x-p.x,y-p.y
        local weight=1/(dx*dx+dy*dy+144)^2
        total=total+weight
        level=level+p.level*weight
        foot=foot+p.foot*weight
      end
      local rise=math.max(0,foot/total-y)/16
      local height=level/total+rise
      local forward=top+y/16+rise
      local tile=1/math.max(.25*cam.tall,cam.tall-lens*(forward*cos+height*sin))
      local u=.5+(left+x/16)*tile*view.height/view.width
      local v=.5+(forward*sin-height*cos)*tile
      mesh:setVertex(j*(n+1)+i+1,u*view.width,v*view.height,tile,i/n,j/n)
    end
  end
  mesh:setTexture(f.frame)
  g.setColor(1,1,1,1)
  g.setBlendMode("alpha","premultiplied")
  if view.depth.active then view.depth:paint(mesh,0,0,.12) else g.draw(mesh) end
  g.setBlendMode("alpha","alphamultiply")
  mesh:setTexture()
end
