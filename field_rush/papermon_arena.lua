-- Convert only the static cells. RTC still owns movement, breakable
-- cover, water status, court markings and the telegraph on each pad.
local Tiles=require("src.core.game3.tileset_native")
local Map=require("src.core.game3.map")
-- Resolve each pair through the game's map catalog. FireRed and LeafGreen
-- can have different pair names for the same metatile bank.
-- Rows hold the source map, floor, solid tile and optional map type
-- (3 for outdoor terrain, 4 for caves, otherwise 8 for a room).
local courts={
  brock={"PEWTER_CITY_GYM",0x294,0x2a3},
  misty={"CERULEAN_CITY_GYM",0x281,0x2d2},
  surge={"VERMILION_CITY_GYM",0x281,0x2b8},
  erika={"CELADON_CITY_GYM",0x281,0x295},
  koga={"FUCHSIA_CITY_GYM",0x281,0x298},
  sabrina={"SAFFRON_CITY_GYM",0x281,0x28c},
  blaine={"CINNABAR_ISLAND_GYM",0x281,0x2b0},
  giovanni={"VIRIDIAN_CITY_GYM",0x281,0x29b},
}
local splitReef=0x110
local themes={
  route={"ROUTE_1",0x001,5,3},
  forest={"VIRIDIAN_FOREST",0x001,5,3},
  urban={"SAFFRON_CITY",0x2e9,5,3},
  mountain={"ROUTE_9",0xd9,0x79,3},
  beach={"ROUTE_19",0x115,0x9f,3},
  ocean={"ROUTE_19",0x12b,splitReef,3},
  -- S.S. Anne's exterior supplies wooden pier panels and cargo crates.
  harbor={"SSANNE_EXTERIOR",0x1c6,0x31f,3},
  desert={"ROUTE_19",0x115,0x9f,3},
  cave={"MT_MOON_1F",0x281,0x282,4},
  ruins={"CERULEAN_CAVE_1F",0x281,0x283,4},
  volcanic={"MT_EMBER_EXTERIOR",0x385,0x9f,3},
  underwater={"SEAFOAM_ISLANDS_B4F",0x281,0x282,4},
  indoor=courts.koga,
  industrial=courts.surge,
}
-- Cerulean's pool builder needs a full back wall before the first dry
-- row, an ivory deck and swimmable cells. The back wall occupies two
-- extra rows north of the arena and the solid northern boundary.
local function pool(t,x,y)
  if y<1 then return ({0x286,0x28e,0x296})[y+3],7 end
  if x==0 then return 0x2ae,7 end
  if x==t.columns-1 then return 0x2af,7 end
  if y==t.rows-1 then return 8,7 end
  local i=y*t.columns+x
  if t.blocks[i] then return t.blocks[i+t.columns] and 0x2d0 or 0x2d2,7 end
  if t.floor[i]=="water" then return 0x291,0x29 end
  return t.floor[i]=="plank" and 0x2c1 or 0x281,0
end

-- Papermon anchors an offshore rock to the shared corner of up to
-- four blocked water cells. Prefer other reef cells to open water.
-- At a narrow inlet, touch the sand before the trainer's platform.
local function reef(t,x,y)
  local function score(u,v)
    if u<0 or v<0 or u>=t.columns or v>=t.rows then return 0 end
    local i=v*t.columns+u
    if t.floor[i]=="plank" then return -16 end
    if t.floor[i]=="sand" then return -4 end
    return t.blocks[i] and 1 or 0
  end
  local best,mid=-math.huge
  for j=0,1 do for i=0,1 do
    local u,v=x+1-2*i,y+1-2*j
    local n=score(u,y)+score(x,v)+score(u,v)
    if n>best then best,mid=n,splitReef+i+8*j end
  end end
  return mid
end

local function tile(t,bank,x,y)
  if t.leader=="misty" then return pool(t,x,y) end
  -- Vermilion's rear wall needs a cap row above the solid boundary
  -- for Papermon to join the corners. Leave the bins on the court.
  if t.leader=="surge" and y<=0 then
    if x==0 then return y<0 and 0x288 or 0x290,7 end
    if x==t.columns-1 then return y<0 and 0x28f or 0x297,7 end
    return 0x292,7
  end
  local outside=x<0 or y<0 or x>=t.columns or y>=t.rows
  local i=y*t.columns+x
  local block=not outside and t.blocks[i]
  local kind=not outside and t.floor[i]
  if outside then
    if t.theme=="ocean" or t.theme=="harbor" or t.theme=="beach" and y>0 then return 0x12b,0x29 end
    if t.theme=="route" or t.theme=="forest" then
      -- Limit the number of fully modelled trees outside the playable area.
      if x< -4 or y< -4 or x>=t.columns+4 or y>=t.rows+4 then return 1,0 end
      return (y%2==0 and 0x1c or 0x14)+x%2,7
    end
    return bank[2],0
  end
  if block then
    if t.leader=="giovanni" and t.blocks[i-t.columns] then return 0x2a3,7 end
    if block=="reef" then return reef(t,x,y),7 end
    -- The outer ring keeps the layout's base material even where
    -- the beach or the pier gives way to open water.
    if (t.theme=="harbor" or t.theme=="beach") and not t.leader
        and (x==0 or y==0 or x==t.columns-1 or y==t.rows-1) then
      local u=math.max(1,math.min(t.columns-2,x))
      local v=math.max(1,math.min(t.rows-2,y))
      if t.floor[v*t.columns+u]=="water" then
        return splitReef+(x==0 and 1 or 0)+(y==0 and 8 or 0),7
      end
    end
    return bank[3],7
  end
  if t.leader then
    if t.leader=="erika" then return (x+y)%2+0x281,0 end
    return bank[2],0
  end
  if kind=="water" then
    if t.floor[i-t.columns]=="sand" then return 0x1d9,0x29 end
    return 0x12b,0x29
  end
  if kind=="grass" then return 0xd,0 end
  if kind=="meadow" then return 1,0 end
  if kind=="earth" then return t.theme=="cave" and 0x2fc or 0xdc,0 end
  if kind=="sand" then return 0x115,0 end
  if kind=="plank" then return 0x1c6,0 end
  if kind=="stairs" then return 0x91,0 end
  if kind=="summit" then return 1,0 end
  if kind=="shale" then return 0xdc,0 end
  if kind=="stone" and t.theme=="volcanic" then return 0xd9,0 end
  return bank[2],0
end

return function(s)
  local t=s.ground.layout
  local bank=courts[t.leader] or (not t.leader and themes[t.theme])
  if not bank then return end
  local id="FR_"..bank[1]
  local def=s.game.data.maps[id]
  if not def then return end
  local pair=def.pair or (def.midLayout or Map.ensureMidLayout(s.game,id,def) or {}).pair
  if not pair or not Tiles.ready(pair) then return end
  -- Surround outdoor arenas with their own terrain. The suspended
  -- player's real connected maps must not intrude into the camera.
  local dx=bank[4] and 14 or 0
  local dy=t.leader=="misty" and 2 or t.leader=="surge" and 1 or dx
  local w,h=t.columns+2*dx,t.rows+dy+dx
  local layout={pair=pair,width=w,height=h}
  local mids,collision={},{}
  for y=0,h-1 do for x=0,w-1 do
    local i=y*w+x
    mids[i],collision[i]=tile(t,bank,x-dx,y-dy)
  end end
  -- Only place full trees inside a solid 2x2 footprint.
  if not t.leader and t.theme=="forest" then
    for y=0,t.rows-2 do for x=0,t.columns-2 do
      local i,j=y*t.columns+x,(y+dy)*w+x+dx
      if t.blocks[i]=="tree" and t.blocks[i+1]=="tree" and t.blocks[i+t.columns]=="tree"
          and t.blocks[i+t.columns+1]=="tree" and mids[j]==bank[3] then
        mids[j],mids[j+1],mids[j+w],mids[j+w+1]=0x1c,0x1d,0x14,0x15
      end
    end end
  end
  local function outside(x,y)return x<0 or y<0 or x>=w or y>=h end
  function layout:midAt(x,y)
    if outside(x,y) then return bank[4] and bank[2] or 8 end
    return mids[y*w+x]
  end
  function layout:collAt(x,y)
    if outside(x,y) then return 255 end
    return collision[y*w+x]
  end
  function layout:elevAt(x,y)
    local c=self:collAt(x,y)
    return c==0x29 and 1 or c==0 and 3 or 0
  end
  return {midLayout=layout,pair=pair,width=w,height=h,mapType=bank[4] or 8},dx,dy
end
