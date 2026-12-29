-- A standalone R/S installation still has battle balls and berry pictures.
-- Draw small medicine, revive and boost symbols for the missing bag art.
local g=love.graphics
return function(id)
  local data=love.image.newImageData(24,24)
  local colors={
    [13]=0x9663da,[14]=0xeaa138,[15]=0x61b989,[16]=0xe67561,[17]=0x59b9d2,[18]=0xeed451,
    [19]=0x5dcb70,[20]=0x479ccb,[21]=0xe75696,[22]=0xec7046,[23]=0xdbb944,[24]=0xe4af35,[25]=0xf8d84c,
    [26]=0x5fbde0,[27]=0xe65753,[28]=0xf1d548,[29]=0xe0d9af,[30]=0x8ca856,[31]=0xad764a,[32]=0x76a369,[33]=0x9cbd4d,
    [34]=0x9671e9,[35]=0xe684aa,[36]=0x54b7b9,[37]=0xeabc49,[38]=0xce8138,[39]=0x5088dd,[40]=0xffcd42,[41]=0xe95858,
    [73]=0x7286ac,[74]=0xe79a38,[75]=0xe25a67,[76]=0x5485db,[77]=0x54bd97,[78]=0xec9835,[79]=0x9861d5,
  }
  local c=colors[id] or 0x4db299
  local r,gc,b=math.floor(c/65536)/255,(math.floor(c/256)%256)/255,(c%256)/255
  local ink={.19,.20,.27}
  local main,shade,light={r,gc,b},{r*.7,gc*.67,b*.76},{.6+r*.4,.6+gc*.4,.6+b*.4}
  local white={1,1,.96}
  local function box(x,y,w,h,color)
    for j=y,y+h-1 do for i=x,x+w-1 do data:setPixel(i,j,color[1],color[2],color[3],1) end end
  end
  if id==24 or id==25 then
    for y=3,20 do
      local d=math.min(y-3,20-y)
      box(11-d,y,2+2*d,1,ink)
      if d>0 then box(12-d,y,d,1,y<12 and light or main);box(12,y,d,1,y<12 and main or shade) end
    end
    if id==25 then box(8,11,8,2,white);box(11,8,2,8,white) end
  else
    local boost=id>=73 and id<=79
    box(8,3,8,6,ink);box(9,4,6,3,main);box(10,4,2,3,light)
    if id>=13 and id<=23 then
      box(4,2,12,4,ink);box(5,3,9,2,light);box(5,5,2,3,ink)
    end
    box(6,8,12,14,ink);box(5,10,14,10,ink)
    box(7,9,10,12,shade);box(6,10,12,9,main)
    box(7,9,9,2,light);box(6,11,2,6,light);box(7,10,2,2,white)
    if boost then
      for i=0,3 do box(11-i,11+i,2+i*2,1,white) end
      box(11,15,2,3,white)
    else
      box(9,14,6,2,white);box(11,12,2,6,white)
    end
  end
  local img=g.newImage(data)
  img:setFilter("nearest","nearest")
  return img
end
