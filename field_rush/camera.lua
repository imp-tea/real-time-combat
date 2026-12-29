-- Use FireRed's normal viewport. Keep the map still inside the central area
-- and scroll only when the controlled fighter walks beyond it.
local Renderer=require("src.render.Renderer")
local View=require("src.core.game3.field_view")
local P=require("src.core.game3.player")
local Camera={}

local function clamp(value,low,high)
  return math.min(high,math.max(low,value))
end

-- Pick the opening view once, including the trainers' retreat destinations.
-- Leave the exploration view alone when the whole opening already fits.
local function opening(s,w,h)
  local stage=s.ground
  local x,y=P.px+8-stage.ox,P.py+8-stage.oy
  local left,right,top,bottom=x,x,y,y
  local function include(a)
    left,right=math.min(left,a.x),math.max(right,a.x)
    top,bottom=math.min(top,a.y),math.max(bottom,a.y)
  end
  for _,a in ipairs(s.world.actors) do include(a) end
  for _,body in ipairs(stage.trainerCrossings) do include(body) end
  local function fit(center,lo,hi,size)
    if hi-lo>size then return (lo+hi)/2 end
    return clamp(center,hi-size/2,lo+size/2)
  end
  return fit(x,left-16,right+16,w),fit(y,top-32,bottom+12,h)
end

-- Ease only the battle's displacement from Red. Keep the scroll position
-- for the reverse trip if a catch leaves other opponents on the field.
local function battleWeight(s)
  local p=s.returnPan
  if not p then return s.returnedToField and 0 or 1 end
  local t=p.age/p.duration
  local progress=t*t*(3-2*t)
  return p.toActor and progress or 1-progress
end

function Camera.frame(s,view)
  local w,h=Renderer:worldViewSize()
  local stage,a=s.ground,s.world.actors[1]
  if stage.layout then
    -- This camera lives in battle coordinates. Never pan the suspended map.
    local function follow(last,point,extent,size,margin)
      if size>=extent then return extent/2 end
      return clamp(clamp(last or extent/2,point-margin,point+margin),size/2,extent-size/2)
    end
    s.scrollX=follow(s.scrollX,a.x,s.world.w,w,math.min(w/4,48))
    s.scrollY=follow(s.scrollY,a.y,s.world.h,h,math.min(h/4,40))
    local bounds={x=math.floor(s.scrollX-w/2),y=math.floor(s.scrollY-h/2),width=w,height=h}
    s.lastCamera,s.fieldCanvas,s.audioCamera=bounds,bounds,bounds
    s.frame=view.field(s)
    return
  end
  local x,y=s.scrollX,s.scrollY
  if not x then x,y=opening(s,w,h) end
  if not (s.lesson or s.returnPan or s.returnedToField) then
    local dx,dy=math.min(40,w/5),math.min(24,h/6)
    x,y=clamp(x,a.x-dx,a.x+dx),clamp(y,a.y-dy,a.y+dy)
  end
  s.scrollX,s.scrollY=x,y
  local px,py=math.floor(P.px+8-w/2),math.floor(P.py+8-h/2)
  local weight=battleWeight(s)
  local dx,dy=math.floor(stage.ox+x-w/2)-px,math.floor(stage.oy+y-h/2)-py
  local ox=s.basePanX+math.floor(dx*weight+.5)
  local oy=s.basePanY+math.floor(dy*weight+.5)
  View.setCameraPanning(ox,oy)
  local bounds={x=px+ox,y=py+oy,width=w,height=h}
  s.lastCamera,s.fieldCanvas,s.audioCamera=bounds,bounds,bounds
  s.frame=view.field(s)
end
return Camera
