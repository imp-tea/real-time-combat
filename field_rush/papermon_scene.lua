-- Papermon remembers the last field context for Battle Views.
-- Seed it once with a private map lookup for the court, or a perspective
-- camera for HGSS. Never replace a session, map, pipeline level or actor.
local function brock(stage)
  local t=stage.layout
  local w,h=t.columns,t.rows
  local layout={pair="pewter_gym",width=w,height=h}
  local function outside(x,y)return x<0 or y<0 or x>=w or y>=h end
  function layout:midAt(x,y)
    if outside(x,y) then return 8 end
    -- Pewter Gym's gravel boulders have their own geometry and shadows.
    -- Permanent obstacles alone go in the map. The four breakable rocks
    -- are still RTC actors so damage and removal work during the fight.
    if t.blocks[y*w+x] then return 0x2a3 end
    return 0x294
  end
  function layout:collAt(x,y)
    if outside(x,y) then return 255 end
    return t.blocks[y*w+x] and 7 or 0
  end
  function layout:elevAt()return 3 end
  return {midLayout=layout,pair=layout.pair,width=w,height=h,mapType=8}
end

-- Only use the context handoff on versions with the reviewed draw path.
local reviewed={["1.14.1"]=true,["1.14.2"]=true,["1.15.0"]=true,["1.15.1"]=true,["1.15.2"]=true}
return function(s,version)
  if not reviewed[version] then return end
  local game=s.game
  if s.ground.layout then
    local id=s.session.map
    if id~="FR_PEWTER_CITY_GYM" or s.ground.layout.leader~="brock" then return end
    local maps=game.data.maps
    if maps[id].midLayout.pair~="pewter_gym" then return end
    local overlay=setmetatable({[id]=brock(s.ground)},{__index=maps})
    local data=setmetatable({maps=overlay},{__index=game.data})
    game=setmetatable({data=data},{__index=game})
  end
  local scene={}
  function scene:prepare(draw,id,ctx,x,y,tall,pitch,fov)
    if self.ready then return true end
    local view=setmetatable({game=game,level=1,transition=false,
      battle={x=x+.5,z=y+.78,tall=tall,pitch=pitch,fov=fov}},{__index=ctx})
    if not draw(id,view) then return end
    self.ready=true
    return true
  end
  return scene
end
