-- A common 24px icon for the selector and half-sized held-item cues.
-- Ruby/Sapphire have no bag icons. When playing a game that does have
-- them, render a compact sheet once for this installation's R/S HUD.
local mod,load=...
local profile=require("src.core.game3.profile").active()
local Contract=require("src.import.CacheContract")
local Items=require("src.core.game3.items_data")
local g=love.graphics
local function key(game)
  local marker=Contract.readMarker(game)
  if Contract.markerMatches(game,marker) then
    return game.."/battle-icons-v1-"..marker:sub(-40)..".png"
  end
end
local function cell(id)return id%16*24,math.floor(id/16)*24 end
local function sheet(path)
  local bytes=path and mod.cache:read(path)
  if not bytes then return end
  local ok,img=pcall(g.newImage,love.filesystem.newFileData(bytes,"icons.png"))
  if ok and img:getWidth()==384 and img:getHeight()==384 then
    img:setFilter("nearest","nearest")
    return img
  end
end
local function prepareSheet(draw)
  local path=key(profile.id)
  if not path or sheet(path) then return end
  local canvas=g.newCanvas(384,384,{dpiscale=1})
  g.push("all")
  local ok,err=pcall(function()
    g.setCanvas(canvas);g.origin();g.setScissor();g.setShader();g.setStencilTest()
    g.setBlendMode("replace");g.clear(0,0,0,0)
    -- The battle items and held equipment share their indices across Gen 3.
    for id=1,255 do draw(id,cell(id)) end
  end)
  g.pop()
  if not ok then error(err) end
  local data=canvas:newImageData()
  local bytes=data:encode("png"):getString()
  data:release();canvas:release()
  assert(mod.cache:write(path,bytes))
end
local function share(draw)
  local ok,err=pcall(prepareSheet,draw)
  if not ok then mod.log:warn("Optional item icons: "..tostring(err)) end
end

if profile.family=="frlg" then
  local bag=require("src.ui.game3.bag_chrome")
  share(bag.drawItemIcon)
  return bag.drawItemIcon
end

local kit=require("src.ui.game3.rse.scene_kit")
if profile.id=="emerald" then
  local bag=require("src.ui.game3.rse.bag_chrome")
  local manifest=bag.manifest()
  local icons=manifest and manifest.icons
  -- Some graphics devices cannot upload the full height of the strip.
  local ok,image=pcall(function()return icons and kit.rgbaImage(icons.rgba,icons.w,icons.h)end)
  if ok and image then
    share(bag.drawItemIcon)
    -- The fourth argument of Emerald's renderer is rotation, not scale.
    return function(item,x,y,scale)
      local id=Items.toNumericId(item)
      if not id or id<=0 or id>=icons.count then return false end
      g.push();g.translate(x,y);g.scale(scale or 1)
      bag.drawItemIcon(id,0,0)
      g.pop()
      return true
    end
  end
end

local atlas=sheet(key("emerald")) or sheet(key("firered")) or sheet(key("leafgreen"))
local fallback=load("rs_item.lua")
local icons={}
local function resolve(id)
  if atlas and id<256 then
    local x,y=cell(id)
    return {image=atlas,quad=g.newQuad(x,y,24,24,384,384)}
  end
  if id<=12 then
    local ball=require("src.core.game3.battle.ball_open").ballIdForItem(id)
    local img,quad=require("src.core.game3.battle.ui").ballQuad(ball,0)
    if img and quad then return {image=img,quad=quad,offset=4} end
  end
  if profile.font.nativeLayout=="rs" and id>=133 and id<=175 then
    local tag=kit.manifest("rse/berry_tag")
    local entry=tag and tag.berries[id-tag.firstItem+1]
    local img=entry and kit.image(entry.png)
    if img then return {image=img,shrink=.5} end
  end
  return {image=fallback(id)}
end

return function(item,x,y,scale)
  local id=Items.toNumericId(item)
  if not id or id<=0 then return false end
  local sprite=icons[id] or resolve(id)
  icons[id]=sprite
  scale=scale or 1
  g.setColor(1,1,1,1)
  if sprite.quad then
    local pad=(sprite.offset or 0)*scale
    g.draw(sprite.image,sprite.quad,x+pad,y+pad,0,scale,scale)
  else
    local size=scale*(sprite.shrink or 1)
    g.draw(sprite.image,x+12*scale,y+12*scale,0,size,size,sprite.image:getWidth()/2,sprite.image:getHeight()/2)
  end
  return true
end
