local db,rules,shiny,cache=...
local pmd=require("src.import.pmd.PmdImport")
local states={[0]="Walk",[5]="Sleep",[6]="Hurt",[7]="Idle"}
local function sheet(dex,index,key,save,form)
  local sprite=pmd.readPokemon(db.rom,index)
  assert(sprite.dexNumber==dex)
  local w,h,cols=sprite.frameWidth,sprite.frameHeight,math.min(8,#sprite.poses)
  local meta={frameWidth=w,frameHeight=h,frameColumns=cols,anchorX=-sprite.minX,anchorY=-sprite.minY,
    monsterId=index,dexNumber=dex,paletteId=sprite.paletteId,
    directions={"south","southeast","east","northeast","north","northwest","west","southwest"}}
  -- Decode the tile fragments only once for both palettes. The anchor and
  -- cell packing follow gen1recomp's PmdImport.image.
  local draw=require("src.import.pmd.AxSprites").drawPose
  local recolor,alternate=shiny(dex,form),{}
  for bank,palette in pairs(sprite.palettes) do
    alternate[bank]={}
    for i,color in pairs(palette) do alternate[bank][i]=recolor(color) end
  end
  local height=math.ceil(#sprite.poses/cols)*h
  local normal=love.image.newImageData(w*cols,height)
  local variant=love.image.newImageData(w*cols,height)
  for i,pose in ipairs(sprite.poses) do
    local dx,dy=(i-1)%cols*w+meta.anchorX,math.floor((i-1)/cols)*h+meta.anchorY
    draw(pose,function(x,y,index,bank)
      local a,b=sprite.palettes[bank][index],alternate[bank][index]
      normal:setPixel(x+dx,y+dy,a[1]/255,a[2]/255,a[3]/255,1)
      variant:setPixel(x+dx,y+dy,b[1]/255,b[2]/255,b[3]/255,1)
    end)
  end
  save("assets/body/"..key..".png",normal)
  save("assets/shiny/"..key..".png",variant)
  if key:match("^unown") then return meta end
  local body={idle_width=0,idle_height=0,water_idle={},layout=meta,
    sequences=sprite.sequences,animations=sprite.animations}
  local side=0
  for d,sequence in ipairs(sprite.animations[8]) do
    local frame=sprite.sequences[sequence][1]
    local n=frame[1]-1
    local x,y=n%cols*w,math.floor(n/cols)*h
    local l,t,r,b=w,h,0,0
    for v=0,h-1 do
      for u=0,w-1 do
        local _,_,_,a=normal:getPixel(x+u,y+v)
        if a>0 then
          l,t=math.min(l,u),math.min(t,v)
          r,b=math.max(r,u+1),math.max(b,v+1)
        end
      end
    end
    assert(r>l and b>t,"Empty idle pose")
    body.idle_width=math.max(body.idle_width,r-l)
    body.idle_height=math.max(body.idle_height,b-t)
    body.water_idle[d]={height=b-t,bottom=b+frame[4]-meta.anchorY}
    side=side+(r-l+b-t)/16
  end
  body.side=side
  return body
end

-- A single sequence can serve many directions. Expand it only once and
-- keep the compact integer tracks on disk instead of repeating frame tables.
local function hydrate(dex,key,record)
  local animations,sequences,meta=record.animations,record.sequences,record.layout
  local w,h,cols=meta.frameWidth,meta.frameHeight,meta.frameColumns
  local tracks={}
  for i,seq in ipairs(sequences) do
    local frames,ticks={},0
    for j,f in ipairs(seq) do
      local n=f[1]-1
      frames[j]={rect={n%cols*w,math.floor(n/cols)*h,w,h},origin={meta.anchorX,meta.anchorY},
        offset={f[3],f[4]},shadow_offset={f[5],f[6]},duration_ticks=f[2],flags=f[7],
        native_pose_id=n,source_pose_index=f[1]}
      ticks=ticks+f[2]
    end
    tracks[i]={frames=frames,duration_ticks=ticks}
  end
  local body={species_id=dex,name=db.species[dex].name,image="assets/body/"..key..".png",
    clips={},idle_width=record.idle_width,idle_height=record.idle_height,water_idle=record.water_idle}
  local labels=rules.labels[tostring(dex)]
  for i,group in ipairs(animations) do
    local id=string.format("body.%s.%02d",key,i-1)
    local label={name=states[i-1]}
    if labels then label.method,label.name=labels[i]:match("^([^/]+)/(.+)$") end
    if label.name=="Wake" then body.wake_clip=id end
    local dirs={}
    for d,s in ipairs(group) do
      dirs[d]={facing=d-1,name=meta.directions[d],source_sequence_id=s,
        duration_ticks=tracks[s].duration_ticks,frames=tracks[s].frames}
    end
    body.clips[i]={id=id,kind="body",image=body.image,label=label,directions=dirs,
      native={species_id=dex,body_animation_id=i-1}}
  end
  return body
end

return function(lib,progress)
  local sizes,sorted={},{}
  -- PMD stores snowy, sunny, rainy. The GBA portraits use sun, rain, hail.
  local castform={{"sun",378},{"rain",379},{"hail",377}}
  local total=#db.species+#db.forms+#castform
  for dex,row in ipairs(db.species) do
    local key=string.format("%03d",dex)
    local record=cache.record("sprites/"..key,function(save) return sheet(dex,row.index,key,save) end)
    local id=tostring(dex)
    lib.bodies[id]=hydrate(dex,key,record)
    sizes[dex]=record.side
    if dex<=151 then sorted[dex]=record.side end
    progress("Preparing fighters",dex,total)
  end
  for i,row in ipairs(db.forms) do
    lib.unownLayouts[row.key]=cache.record("sprites/"..row.key,function(save)
      return sheet(201,row.index,row.key,save)
    end)
    progress("Preparing fighters",#db.species+i,total)
  end
  -- Each weather form has its own pose numbering and animation tracks.
  lib.castform={}
  for form,row in ipairs(castform) do
    local key="castform_"..row[1]
    local record=cache.record("sprites/"..key,function(save)
      return sheet(351,row[2],key,save,form)
    end)
    local body=hydrate(351,key,record)
    body.form=form
    lib.castform[row[1]]=body
    progress("Preparing fighters",#db.species+#db.forms+form,total)
  end
  table.sort(sorted)
  local function round(x) return tonumber(string.format("%.6f",x)) end
  for dex,side in ipairs(sizes) do
    local size=math.sqrt(side/sorted[76])
    if dex<=151 then size=round(size) end
    local reach=1+1.25*(size-1)
    local scales=dex<=151 and lib.scales or lib.rescueScales
    scales[tostring(dex)]={size=size,reach=dex<=151 and round(reach) or reach}
  end
end
