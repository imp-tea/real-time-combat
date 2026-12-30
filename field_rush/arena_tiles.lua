-- Paint the static tile plane once. The active game's own matching, uniform
-- floor tiles can be sampled from its loaded atlas. No atlas is exported.
local Layout,landscape=...
local Native=require("src.core.game3.tileset_native")
local MB=require("src.core.game3.mb")
local C=require("src.core.game3.collision")
local Player=require("src.core.game3.player")
local g=love.graphics
local Tiles={}
local materials={
  meadow={0x94d878,0x79c76d,0xb1e58a},grass={0x57b866,0x2e8957,0x9ee361},
  earth={0xdfb57a,0xca9862,0xf5d297},sand={0xf1d491,0xe3b777,0xffebb5},
  stone={0xb89a8d,0xa28780,0xd4b69a},ash={0x84727c,0x685965,0xb1948a},
  water={0x42afd2,0x258bc3,0xa6f5ef},deep={0x39377d,0x2e2b72,0x7367bb},
  shelf={0x826ad0,0x644ead,0xb089ea},
  alpine={0x7bc7a1,0x5aae88,0xabe1ab},summit={0x9cd69b,0x73ba8c,0xc9eaa8},
  shale={0xc49a84,0x9c7266,0xe7b991},
  paving={0xb5c0bb,0x93a8ac,0xced9ce},tile={0xb5d4d5,0x86abb8,0xdaefea},
  plank={0xcf935f,0x9d6853,0xf2bb79},steel={0x8098ab,0x566a80,0xb2c9d0},
  violet={0x958abe,0x766da1,0xbeb3dc},mat={0xe3c585,0xba8c63,0xf8dfa0},
  ice={0x90dce5,0x62b9d2,0xd4ffff},wire={0x536475,0x33445b,0xffdc66},
}
local objects={
  bush={0x205351,0x27855b,0x53b85e,0xa4dc68},hedge={0x205551,0x358454,0x69b953,0xb5e774},
  rock={0x51434e,0x795f60,0xa98370,0xe6bd8a},basalt={0x392f46,0x594455,0x8a5963,0xe9865d},
  reef={0x285575,0x307297,0x50979d,0xa5d9bd},
  column={0x49526a,0x748198,0xbccad4,0xf1f1de},post={0x583f43,0x875953,0xbd865a,0xfad48a},
  coil={0x313953,0x485374,0x8babb6,0xffd542},crate={0x5c454b,0x946041,0xcb9255,0xffce80},
}
local accents={brock=0xfde4ae,misty=0xf4ffff,surge=0xffec66,erika=0xfff5bc,koga=0xeac7ff,
  blaine=0xffb460,sabrina=0xffbfeb,giovanni=0xffecbe,roxanne=0xffea96,brawly=0xfff9ec,
  wattson=0xa3ffff,flannery=0xffdf9d,norman=0xfff4d6,winona=0xafffea,twins=0xb8ffff,
  wallace=0xfffbed,juan=0xfffdd2}
local function color(c,a)
  g.setColor(math.floor(c/65536)/255,math.floor(c/256)%256/255,c%256/255,a or 1)
end
local function box(c,x,y,w,h,a)
  color(c,a);g.rectangle("fill",x,y,w,h)
end
local Landscape=landscape(box)
local function nativeTiles(s,t)
  local def=s.game.data.maps[s.session.map]
  local m=def.midLayout
  local pair=def.pair or m.pair
  if not pair or not Native.ready(pair) then return end
  local ts=Native.get(pair)
  if not ts or not ts.image then return end
  -- A NORMAL tile may be tan dirt even in the middle of a green route.
  local allowed={cave="stone",desert="sand",urban="paving"}
  local candidates={}
  for y=Player.cellY-8,Player.cellY+8 do for x=Player.cellX-10,Player.cellX+10 do
    if x>0 and y>0 and C.inBounds(x+1,y+1) then
      local b=C.behavior(x,y)
      local kind=b==MB.TALL_GRASS and "grass" or b==MB.SAND and "sand"
        or b==MB.NORMAL and not t.leader and allowed[t.theme]
      if kind and C.isWalkable(x,y) then
        local mid=m:midAt(x,y)
        if mid==m:midAt(x+1,y) and mid==m:midAt(x,y+1) and mid==m:midAt(x+1,y+1) then
          local row=candidates[kind] or {}
          candidates[kind]=row
          row[mid]=(row[mid] or 0)+1
        end
      end
    end
  end end
  local quads={}
  for kind,row in pairs(candidates) do
    local chosen,best=nil,1
    for mid,count in pairs(row) do
      if count>best or chosen and count==best and mid<chosen then chosen,best=mid,count end
    end
    if chosen then quads[kind]=Native.quad(ts,Native.slotFor(ts,chosen)) end
  end
  return ts.image,quads
end
local function floorTile(t,i,x,y,rng,image,quads)
  local kind=t.floor[i]
  local c=materials[kind]
  if kind=="stairs" then return Landscape.stairs(t,i,x,y) end
  if image and quads[kind] then
    g.setColor(1,1,1,1);g.draw(image,quads[kind],x,y)
  else
    box(c[1],x,y,16,16)
    if kind=="water" then
      box(c[2],x,y+8,16,8,.13)
      box(c[3],x+rng(0,7),y+rng(1,14),rng(3,8),1,.45)
    elseif kind=="grass" then
      for k=1,10 do
        local u,v=x+rng(1,13),y+rng(2,14)
        box(c[2],u,v,3,2);box(c[3],u,v-2,1,3);box(c[3],u+2,v-1,1,2)
      end
    elseif kind=="wire" then
      for j=3,11,4 do box(c[3],x,y+j,16,1);box(c[2],x,y+j+1,16,1) end
    elseif kind=="plank" then
      for j=0,15,8 do
        box(c[2],x,y+j,16,1);box(c[3],x,y+j+1,16,1,.6)
        box(c[2],x+rng(1,7),y+j+4,rng(3,8),1,.36)
      end
      box(c[2],x,y,1,8);box(c[2],x+8,y+8,1,8)
    elseif kind=="meadow" or kind=="stone" or kind=="sand" or kind=="earth" or kind=="ash"
        or kind=="summit" or kind=="shale" or kind=="alpine" or kind=="shelf" then
      for k=1,t.theme=="mountain" and 9 or 4 do
        local u,v=x+rng(1,12),y+rng(1,13)
        box(c[2],u,v,rng(1,3),1,.58);box(c[3],u+1,v+1,2,1,.65)
      end
    elseif kind~="deep" then
      box(c[2],x,y,16,1,.75);box(c[2],x,y,1,16,.75)
      box(c[3],x+1,y+1,15,1,.5);box(c[3],x+1,y+2,1,14,.5)
      if kind=="steel" then box(c[2],x+3,y+3,2,2);box(c[3],x+3,y+3,2,1) end
      if kind=="ice" then
        for k=0,6 do box(c[3],x+4+k,y+9-k,2,1,.55) end
      end
    end
  end
  if t.theme=="underwater" then Landscape.seabed(t,i,x,y,rng) end
  local water=kind=="water"
  local path=kind=="earth" and t.base=="meadow"
  if water or path then
    local edge=water and 0xdeffef or 0xf6d793
    if t.floor[i-t.columns]~=kind then
      box(c[2],x,y,16,4);box(edge,x,y,16,1);box(edge,x+2,y+1,6,1)
    end
    if t.floor[i+t.columns]~=kind then box(edge,x,y+14,16,2) end
    if t.floor[i-1]~=kind then box(edge,x,y,2,16) end
    if t.floor[i+1]~=kind then box(edge,x+14,y,2,16) end
  end
end

local function obstacle(kind,x,y,rng)
  local c=objects[kind]
  local function b(i,u,v,w,h) box(c[i],x+u,y+v,w,h) end
  box(0x28243d,x-1,y+6,18,12,.28)
  if kind=="rock" or kind=="basalt" or kind=="reef" then
    b(1,0,4,16,10);b(1,2,1,12,15);b(2,1,5,14,8);b(2,3,3,10,12)
    b(3,2,4,10,6);b(3,4,2,8,10);b(4,4,2,7,2);b(4,2,4,2,3)
    b(2,9,7,3,4);b(1,11,10,2,3);b(3,5,13,3,1)
    if rng(1,3)==2 then b(4,6,6,2,2) end
  elseif kind=="bush" or kind=="hedge" then
    b(1,2,1,12,15);b(1,0,3,16,11);b(2,1,3,14,9);b(2,3,1,10,13)
    for j=0,2 do for k=0,1 do
      local u,v=2+k*6+rng(0,1),j*4
      b(3,u,v,5,4);b(3,u-1,v+1,7,2);b(4,u,v,4,1);b(4,u-1,v+1,2,1)
    end end
    if kind=="hedge" then box(0xffdfde,x+5,y+4,3,3);box(0xf79789,x+6,y+5,1,1) end
  else
    b(1,0,0,16,16);b(2,1,1,14,14);b(3,2,1,11,13);b(4,2,1,2,13)
    if kind=="crate" then
      b(2,2,3,12,10);b(3,3,4,10,8)
      for j=2,12 do b(2,j,j,2,2);b(4,j,14-j,2,1) end
      b(4,1,1,14,1)
    else
      b(2,7,5,1,9);b(2,10,5,1,9);b(1,1,4,14,2);b(4,1,1,14,2)
      b(2,1,13,14,1);b(3,1,14,14,1)
      if kind=="coil" then b(1,3,6,10,7);b(4,4,7,8,2);b(4,4,10,8,2) end
    end
  end
end
function Tiles.markings(t)
  local c=accents[t.leader]
  local x,y=t.columns*8,t.rows*8
  g.setLineStyle("rough");g.setLineWidth(2)
  color(c,.72)
  g.rectangle("line",x-104,y-64,208,128)
  if t.pattern=="ring" then g.ellipse("line",x,y,79,53,46)
  elseif t.pattern=="grid" then
    for _,d in ipairs({-1,1}) do g.line(x+82*d,y-64,x+82*d,y-28,x+62*d,y-12,x+62*d,y+12,x+82*d,y+28,x+82*d,y+64) end
  elseif t.pattern=="garden" then
    for i=0,7 do
      g.circle("line",x+math.cos(i*math.pi/4)*20,y+math.sin(i*math.pi/4)*20,9,12)
    end
  elseif t.pattern=="pool" then
    for _,d in ipairs({-1,1}) do g.arc("line","open",x+d*69,y,23,-math.pi/2,math.pi/2,24) end
  end
  g.line(x,y-64,x,y-16);g.line(x,y+16,x,y+64)
  g.circle("line",x,y,16,24);g.circle("line",x,y,5,12)
  for _,d in ipairs({-1,1}) do
    box(c,x+d*104-3,y-67,6,6);box(c,x+d*104-3,y+61,6,6)
    box(c,x+d*40-9,y-1,18,2,.65)
  end
end
local function startLayer(t)
  local canvas=g.newCanvas(t.columns*16,t.rows*16,{dpiscale=1})
  canvas:setFilter("nearest","nearest")
  g.push("all");g.setCanvas(canvas);g.origin();g.setShader();g.setScissor()
  g.clear(0,0,0,0)
  return canvas
end

local function conductivePlate(x,y)
  -- Leave the gym floor visible between walkable contacts.
  box(0x786341,x+1,y+1,14,14,.8)
  box(0xffef9a,x+1,y+14,14,1)
  box(0x495060,x+2,y+2,12,12,.8)
  box(0x8d8b79,x+3,y+3,10,10)
  local bolt=0xffeb60
  for j=0,3 do
    box(bolt,x+8-j,y+3+j,3,1)
    box(bolt,x+8-j,y+9+j,4-j,1)
  end
  box(bolt,x+4,y+7,8,2)
end

-- Papermon supplies the scenery. Bake only RTC's markings and materials
-- missing from the room's tileset, leaving the moving water unobstructed.
function Tiles.decals(t)
  local canvas=startLayer(t)
  local rng=Layout.random(t.seed)
  for i=0,t.columns*t.rows-1 do
    local kind=t.floor[i]
    if not t.blocks[i] and (kind=="wire" or kind=="mat" or t.leader=="erika" and kind=="grass"
        or t.theme=="underwater") then
      local x,y=i%t.columns*16,math.floor(i/t.columns)*16
      if t.leader=="surge" and kind=="wire" then conductivePlate(x,y)
      else floorTile(t,i,x,y,rng) end
    end
  end
  if t.leader then
    Tiles.markings(t)
    g.setBlendMode("replace","premultiplied")
    for i=0,t.columns*t.rows-1 do
      if t.blocks[i] or t.floor[i]=="water" then
        box(0,i%t.columns*16,math.floor(i/t.columns)*16,16,16,0)
      end
    end
  end
  g.pop()
  return canvas
end

local function bake(s,t)
  local image,quads=nativeTiles(s,t)
  local rng=Layout.random(t.seed)
  local canvas=startLayer(t)
  for i=0,t.columns*t.rows-1 do
    floorTile(t,i,i%t.columns*16,math.floor(i/t.columns)*16,rng,image,quads)
  end
  if t.leader then Tiles.markings(t) end
  for i=0,t.columns*t.rows-1 do
    local kind=t.blocks[i]
    if kind then
      local x,y=i%t.columns*16,math.floor(i/t.columns)*16
      if objects[kind] then obstacle(kind,x,y,rng)
      else Landscape.obstacle(t,i,x,y,rng) end
    end
  end
  g.pop()
  return canvas
end

local padColors={warp=0xff99ff,fire=0xff6632,steam=0xe2ffff,poison=0xc888ff,
  orbit=0xfff3c4,sand=0xffd66e,charge=0xffee64,pulse=0x6fffff}
function Tiles.draw(s,cx,cy,width,height)
  local t=s.ground.layout
  if not s.floorCanvas then s.floorCanvas=bake(s,t) end
  local time=s.world.time
  box(0x293349,0,0,width,height)
  g.setColor(1,1,1,1);g.draw(s.floorCanvas,-cx,-cy)
  g.push("all");g.translate(-cx,-cy);g.setLineStyle("rough")
  Tiles.ripples(s,cx,cy,width,height)
  Tiles.pads(t,time)
  g.pop()
end
function Tiles.ripples(s,cx,cy,width,height)
  local t,time=s.ground.layout,s.world.time
  for j=math.max(0,math.floor(cy/16)),math.min(t.rows-1,math.floor((cy+height)/16)) do
    for i=math.max(0,math.floor(cx/16)),math.min(t.columns-1,math.floor((cx+width)/16)) do
      if t.theme=="underwater" and (i*7+j*3)%23==0 then
        local u=i*16+6+math.floor(2*math.sin(time+j))
        local v=j*16+14-math.floor((time*6+i*4)%16)
        box(0xd3e5ff,u,v,2,1,.7);box(0xd3e5ff,u-1,v+1,1,2,.56)
        box(0xc4dbff,u+2,v+2,1,1,.4);box(0xc4dbff,u+4,v-5,1,1,.7)
      elseif t.theme~="underwater" and s.ground.water[j*t.columns+i] and (i+j)%3==1 then
        local u=i*16+3+math.floor(math.sin(time*2+j)*2)
        box(0xe7ffff,u,j*16+6,6,1,.72);box(0xe7ffff,u+5,j*16+5,3,1,.57)
      end
    end
  end
  if t.effect=="wind" or t.effect=="current" then
    local sign=math.floor(time/4)%2==0 and 1 or -1
    for i=1,18 do
      local x=(sign*time*46+i*89)%s.world.w
      local y=(i*53)%s.world.h
      if t.effect=="wind" or s.ground.water[math.floor(y/16)*t.columns+math.floor(x/16)] then
        box(0xfaffdf,x,y,12,1,.75);box(0xfaffdf,x+sign*4,y+2,7,1,.48)
      end
    end
  end
end
function Tiles.pads(t,time)
  for _,pad in ipairs(t.pads) do
    local c=padColors[pad.kind]
    local x,y=pad.x,pad.y
    local power=pad.power or 0
    -- Show a brief warning only as a vent charges. The always-active
    -- teleporters get a small glint so their entrances remain discoverable.
    if pad.kind=="warp" then
      local glow=.65+.3*math.sin(time*4)
      box(c,x-5,y-1,10,2,glow);box(c,x-1,y-5,2,10,glow)
      box(0xfffaff,x-1,y-1,2,2)
    elseif power>0 then
      for j=-2,2 do
        local span=18-3*math.abs(j)
        box(c,x-span,y+j*7-3,span*2,7,power*.52)
      end
      for k=1,6 do box(c,x+k*5-18,y+8-((time*47+k*13)%26),2,5,power) end
    end
  end
end
return Tiles
