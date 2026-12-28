-- Red Rescue Team Efo archives use AX tiles but a different pose directory
-- and outer animation index from the species sprites.
local db,cache,variants=...
local byte,word,short,uint,ptr=db.byte,db.word,db.short,db.uint,db.ptr
local draw=require("src.import.pmd.AxSprites").drawPose
local floor,min,max=math.floor,math.min,math.max
local shapes={
  {{8,8},{16,16},{32,32},{64,64}},
  {{16,8},{32,8},{32,16},{64,32}},
  {{8,16},{8,32},{16,32},{32,64}}
}
local names={"south","southeast","east","northeast","north","northwest","west","southwest"}
local function signed(n) return n>=128 and n-256 or n end
local function signed32(n) return n>=2147483648 and n-4294967296 or n end
local function channel(v)
  local n=floor(v*31/256)
  return (8*n+floor(n/4))/255
end
local function palette(address)
  local bank={}
  for i=0,15 do
    local p=address+i*4
    bank[i]={channel(byte(p)),channel(byte(p+1)),channel(byte(p+2))}
  end
  return bank
end
local colors,archives={},{}
local base=ptr(0x510018+496*8+4)
for bank=0,13 do colors[bank]=palette(base+bank*64) end
for i=0,146 do
  local p=0x1740018+i*8
  archives[db.stringAt(ptr(p))]=ptr(p+4)
end

local function poseAt(address,bank,tiles)
  local parts,depths={},{}
  local l,t,r,b=math.huge,math.huge,-math.huge,-math.huge
  local mixed=false
  for i=1,256 do
    local p=address+(i-1)*10
    if short(p)==-1 and word(p+2)==65535 then break end
    assert(short(p)==-1 and byte(p+2)==0,"Unsupported effect part")
    local f1,f2,f3=word(p+4),word(p+6),word(p+8)
    local w,h=unpack(shapes[1+floor(f1/16384)][1+floor(f2/16384)])
    local x,y=f2%512-256,f1%1024-512
    l,t,r,b=min(l,x),min(t,y),max(r,x+w),max(b,y+h)
    depths[i]=signed(byte(p+3))
    if depths[1]~=depths[i] then mixed=true end
    parts[i]={x=x,y=y,w=w,h=h,tile=f3%1024,depth=depths[i],order=i,
      palette=floor(f2/1024)%2==1 and floor(f3/4096) or bank,
      flipX=floor(f2/4096)%2==1,flipY=floor(f2/8192)%2==1}
  end
  table.sort(parts,function(a,b)
    if a.depth==b.depth then return a.order<b.order end
    return a.depth>b.depth
  end)
  return {parts=parts,tiles=tiles,w=r-l,h=b-t,origin={-l,-t},
    part_depth_offsets=mixed and depths or nil,
    depth_offset=not mixed and depths[1]~=0 and depths[1] or nil}
end

local function extract(id,save)
  local p=0xB9CC4+id*36
  local field={animType=uint(p),effectId=uint(p+4),unk8=uint(p+8),animId=uint(p+12),
    unk10=signed32(uint(p+16)),unk14=signed32(uint(p+20)),unk18=byte(p+24),
    unk1c=signed32(uint(p+28)),unk20=signed(byte(p+32)),loop=signed(byte(p+33))}
  local name=string.format("efob%03d",field.effectId)
  local root=ptr(assert(archives[name],name)+4)
  local poses,anims,count=ptr(root),ptr(root+4),uint(root+8)
  local tile=ptr(root+20)
  local tiles=db.rom:sub(tile+1,tile+uint(root+28)*32)
  colors[14]=palette(ptr(root+24))
  local clip={id=string.format("fx.%03d",id),kind="effect",directions={},
    image=string.format("assets/effects/fx-%03d.png",id),
    native={descriptor_id=id,asset=name,animation_id=field.animId,palette_bank=field.unk8,
      loop=field.loop~=0,fields=field}}
  local seen,order={},{}
  local width,height=0,0
  for d=0,7 do
    local aid=field.animId+(count%8==0 and d or 0)
    local start=ptr(ptr(anims+4*aid))
    local frames,total={},0
    for i=0,4095 do
      local q=start+i*12
      local ticks=byte(q)
      if ticks==0 then break end
      local index=short(q+2)
      if not seen[index] then
        local pose=poseAt(ptr(poses+4*index),field.unk8,tiles)
        width,height=max(width,pose.w),max(height,pose.h)
        seen[index]=pose
        order[#order+1]=index
      end
      local pose=seen[index]
      frames[#frames+1]={offset={short(q+4),short(q+6)},shadow_offset={short(q+8),short(q+10)},
        duration_ticks=ticks,flags=byte(q+1),native_pose_id=index,origin=pose.origin,
        part_depth_offsets=pose.part_depth_offsets,depth_offset=pose.depth_offset}
      total=total+ticks
    end
    clip.directions[d+1]={facing=d,name=names[d+1],native_animation_id=aid,
      duration_ticks=total,frames=frames}
  end
  table.sort(order)
  local cols=min(8,#order)
  local sheet=love.image.newImageData(width*cols,height*math.ceil(#order/cols))
  for n,index in ipairs(order) do
    local pose=seen[index]
    local x,y=(n-1)%cols*width,floor((n-1)/cols)*height
    pose.rect={x,y,pose.w,pose.h}
    draw(pose,function(u,v,color,bank)
      local rgb=colors[bank][color]
      sheet:setPixel(x+u+pose.origin[1],y+v+pose.origin[2],rgb[1],rgb[2],rgb[3],1)
    end)
  end
  for _,track in ipairs(clip.directions) do
    for _,f in ipairs(track.frames) do f.rect=seen[f.native_pose_id].rect end
  end
  save(clip.image,sheet)
  local result={[tostring(id)]=clip}
  variants(id,clip,sheet,result,save)
  return result
end
return function(lib,ids,progress)
  assert(#ids==236,"Incomplete combat effects")
  for i,id in ipairs(ids) do
    local records=cache.record("effects/"..id,function(save) return extract(id,save) end)
    for k,clip in pairs(records) do lib.effects[k]=clip end
    progress("Preparing effects",i,#ids)
  end
end
