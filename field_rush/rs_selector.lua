-- Ruby/Sapphire's native Summary indexes the frame but ignores the animation
-- command's hFlip. Bake just the mirrored ends into a private copy of the strip.
local with,current=...
local Summary=require("src.ui.game3.rs.summary_menu")
local Kit=require("src.ui.game3.rse.scene_kit")
local g=love.graphics
local source,selector,atlas
local function build(entry)
  local image=Kit.image(entry.png)
  local w,h=entry.w,entry.h
  local frames=image:getHeight()/h
  local copy={png=entry.png.."#rtc",w=w,h=h,anims={}}
  local flips={}
  for i,anim in ipairs(entry.anims) do
    if anim[1].hFlip then
      copy.anims[i]={{frame=frames+#flips}}
      flips[#flips+1]=g.newQuad(0,anim[1].frame*h,w,h,image:getDimensions())
    else copy.anims[i]=anim end
  end
  local strip=g.newCanvas(w,(frames+#flips)*h,{dpiscale=1})
  strip:setFilter("nearest","nearest")
  g.push("all")
  g.setCanvas(strip);g.origin();g.setShader();g.setScissor()
  g.setBlendMode("replace");g.setColor(1,1,1,1)
  g.draw(image,0,0)
  for i,q in ipairs(flips) do g.draw(image,q,w,(frames+i-1)*h,0,-1,1) end
  g.pop()
  source,selector,atlas=entry,copy,strip
end

local draw=Summary.draw
function Summary.draw()
  if not Summary.open or Summary._page<2 or Summary._state=="normal" or not current() then return draw() end
  local sprites=Summary._man.sprites
  if source~=sprites.moveSelect then build(sprites.moveSelect) end
  local image=Kit.image
  local function lookup(path)
    if path==selector.png then return atlas end
    return image(path)
  end
  -- Only this draw sees the extra frames. Keep the shared manifest and
  -- scene cache unchanged for the rest of the game.
  return with(Kit,"image",lookup,with,sprites,"moveSelect",selector,draw)
end
