-- Field variants are generated from the player's own decoded effect frames.
local min,max,floor=math.min,math.max,math.floor
local function copy(t)
  local result={}
  for k,v in pairs(t) do result[k]=type(v)=="table" and copy(v) or v end
  return result
end
local function bounds(sheet,rect)
  local x,y,w,h=unpack(rect)
  local l,t,r,b,n=w,h,0,0,0
  for v=0,h-1 do
    for u=0,w-1 do
      local _,_,_,a=sheet:getPixel(x+u,y+v)
      if a>0 then
        l,t,r,b=min(l,u),min(t,v),max(r,u+1),max(b,v+1)
        n=n+1
      end
    end
  end
  return l,t,r,b,n
end
local function hold(clip,sheet)
  clip.hold_ticks={}
  for d,track in ipairs(clip.directions) do
    local rows,at={},0
    for i,f in ipairs(track.frames) do
      local _,_,_,_,n=bounds(sheet,f.rect)
      rows[i]={n,at+f.duration_ticks*0.5,at,at+f.duration_ticks}
      at=at+f.duration_ticks
    end
    table.sort(rows,function(a,b) return a[1]>b[1] or a[1]==b[1] and a[2]>b[2] end)
    local top={rows[1],rows[2],rows[3]}
    table.sort(top,function(a,b) return a[2]<b[2] end)
    clip.hold_ticks[d]={ages={top[1][2],top[2][2],top[3][2]},start=top[1][3],["end"]=top[3][4]}
  end
end
-- For multi-shot sprites keep the connected component nearest the centre.
local function single(sheet,rect)
  local x,y,w,h=unpack(rect)
  local seen,best,score={},nil,math.huge
  for i=0,w*h-1 do
    if not seen[i] then
      local group,l,t,r,b,sx,sy={},w,h,0,0,0,0
      local function visit(u,v)
        local pos=v*w+u
        if u<0 or v<0 or u>=w or v>=h or seen[pos] then return end
        seen[pos]=true
        local _,_,_,a=sheet:getPixel(x+u,y+v)
        if a>0 then
          group[#group+1]={u,v}
          l,t,r,b=min(l,u),min(t,v),max(r,u+1),max(b,v+1)
          sx,sy=sx+u,sy+v
        end
      end
      visit(i%w,floor(i/w))
      for _,pixel in ipairs(group) do
        for v=pixel[2]-1,pixel[2]+1 do
          for u=pixel[1]-1,pixel[1]+1 do visit(u,v) end
        end
      end
      if #group>2 then
        local dist=(sx/#group-w/2)^2+(sy/#group-h/2)^2
        if dist<score then score,best=dist,{pixels=group,dx=floor((32-r+l)/2)-l,dy=floor((32-b+t)/2)-t} end
      end
    end
  end
  local tile=love.image.newImageData(32,32)
  for _,pt in ipairs(best.pixels) do
    tile:setPixel(best.dx+pt[1],best.dy+pt[2],sheet:getPixel(x+pt[1],y+pt[2]))
  end
  return tile
end
local names={[74]="flamethrower-centered",[83]="gust-centered",[190]="single-seed",[283]="single-pin"}
return function(id,source,sheet,out,save)
  if id==210 then return hold(source,sheet) end
  local name=names[id]
  if not name then return end
  local clip=copy(source)
  out[name]=clip
  clip.id=id==74 and "fx."..name or name
  local cells,indices={},{}
  local cols=id==74 and 8 or 16
  for _,track in ipairs(clip.directions) do
    for _,f in ipairs(track.frames) do
      if id==83 then
        local l,t,r,b,n=bounds(sheet,f.rect)
        if n>0 then f.origin={floor((l+r)/2),floor((t+b)/2)};f.offset={0,0} end
      else
        local n=#cells
        if id==74 then
          if not indices[f.native_pose_id] then
            local l,t,r,b,count=bounds(sheet,f.rect)
            local tile=love.image.newImageData(32,32)
            if count>0 then
              tile:paste(sheet,floor((32-r+l)/2),floor((32-b+t)/2),f.rect[1]+l,f.rect[2]+t,r-l,b-t)
            end
            cells[n+1]=tile
            indices[f.native_pose_id]=n
          end
          n=indices[f.native_pose_id]
          f.shadow_offset={0,0}
        else cells[n+1]=single(sheet,f.rect) end
        f.rect={n%cols*32,floor(n/cols)*32,32,32}
        f.origin,f.offset={16,16},{0,0}
      end
    end
  end
  if id~=83 then
    local result=love.image.newImageData(cols*32,math.ceil(#cells/cols)*32)
    for i,tile in ipairs(cells) do result:paste(tile,(i-1)%cols*32,floor((i-1)/cols)*32) end
    clip.image=(id==74 and "assets/effects/" or "assets/")..name..".png"
    save(clip.image,result)
  end
end
