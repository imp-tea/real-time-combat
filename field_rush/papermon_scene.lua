-- Papermon remembers the last field context for Battle Views.
-- Seed it once with a private map lookup for the court, or a perspective
-- camera for HGSS. Never replace a session, map, pipeline level or actor.
local arena=...
-- Only use the context handoff on versions with the reviewed draw path.
local reviewed={["1.14.1"]=true,["1.14.2"]=true,["1.15.0"]=true,["1.15.1"]=true,["1.15.2"]=true}
return function(s,version)
  if not reviewed[version] then return end
  local game=s.game
  local scene={dx=0,dy=0}
  if s.ground.layout then
    local id=s.session.map
    local def,dx,dy=arena(s)
    if not def then return end
    scene.dx,scene.dy=dx,dy
    scene.streamed=def.mapType~=8
    local maps=game.data.maps
    local overlay=setmetatable({[id]=def},{__index=maps})
    local data=setmetatable({maps=overlay},{__index=game.data})
    game=setmetatable({data=data},{__index=game})
  end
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
