-- The stock renderer already accepts a composed world image. Render the
-- whole map and its sorted actors together, then crop that image once at
-- display resolution. Menus and HUD keep the normal viewport and scale.
local Renderer=require("src.render.Renderer")
local Zoom=require("src.render.Zoom")
local View=require("src.core.game3.field_view")
local Tilt=require("src.render.Tilt")
local P=require("src.core.game3.player")
local g=love.graphics
local Camera={}
local function present(s,r)
  local frame=s.frame
  local p=frame.projection
  local src=r.worldCanvas
  local w,h=src:getDimensions()
  if frame.fieldEffect then frame.fieldEffect(w,h,false,frame.fieldEffectState) end
  if not p or w~=p.width or h~=p.height then return end
  local ctx=r:worldContext()
  local pw,ph=ctx.pw,ctx.ph
  if not s.canvas or s.canvas:getWidth()~=pw or s.canvas:getHeight()~=ph then
    if s.canvas then s.canvas:release() end
    s.canvas=g.newCanvas(pw,ph,{dpiscale=1})
    s.canvas:setFilter("nearest","nearest")
  end
  local scale=Zoom.scale(r:fitScale())*p.zoom
  local x=math.floor((pw-w*scale)/2)+math.floor(p.dx*scale+.5)
  local y=math.floor((ph-h*scale)/2)+math.floor(p.dy*scale+.5)
  g.push("all")
  g.setCanvas(s.canvas)
  g.origin()
  g.setScissor()
  g.setShader()
  g.setBlendMode("replace","premultiplied")
  g.setColor(1,1,1,1)
  g.draw(src,x,y,0,scale,scale)
  g.pop()
  r:setWorldOverride(s.canvas)
  s.projected={x=x,y=y,scale=scale,zoom=p.zoom}
end
function Camera.attach(s)
  local size,finish=Renderer.worldViewSize,Renderer.endWorldPass
  s.viewSize=function()return size(Renderer)end
  local function active()
    return s.frame and not (s.closed or s.failed or s.evolving or s.choosingReplacement or s.itemPartyOpen or s.captureFlow)
  end
  local function dimensions(r)
    local lens=active() and s.frame.projection
    if lens then return lens.width,lens.height end
    return size(r)
  end
  local function compose(r)
    if active() and not r.worldOverride and not Tilt.active() then
      local depth=g.getStackDepth()
      local ok,msg=pcall(present,s,r)
      if not ok then
        while g.getStackDepth()>depth do g.pop() end
        s.failed=tostring(msg)
      end
    end
    return finish(r)
  end
  Renderer.worldViewSize,Renderer.endWorldPass=dimensions,compose
  return function()
    if Renderer.worldViewSize==dimensions then Renderer.worldViewSize=size end
    if Renderer.endWorldPass==compose then Renderer.endWorldPass=finish end
    if s.canvas then
      if Renderer.worldOverride==s.canvas then Renderer:setWorldOverride(nil) end
      s.canvas:release()
      s.canvas=nil
    end
  end
end
function Camera.frame(s,view)
  local w,h=s.viewSize()
  local frame=view.field(s,w,h)
  -- The Safari fade changes to the bare overworld at full black.
  if not frame.cameraX then
    s.frame,s.projected=nil,nil
    View.setCameraPanning(s.basePanX,s.basePanY)
    return
  end
  if not frame.projection then s.projected=nil end
  s.frame=frame
  local p=frame.projection
  if p then w,h=p.width,p.height end
  local u=frame.cameraBlend or 1
  local x,y=math.floor(P.px+8-w/2),math.floor(P.py+8-h/2)
  local cx=math.floor((x+s.basePanX)*(1-u)+frame.cameraX*u+.5)
  local cy=math.floor((y+s.basePanY)*(1-u)+frame.cameraY*u+.5)
  s.camera={x=cx+w/2-120,y=cy+h/2-80}
  View.setCameraPanning(cx-x,cy-y)
end
return Camera
