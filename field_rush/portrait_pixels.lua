-- Game3 supplies portrait textures. Read back a regular/shiny pair together
-- during import, or one picture when the HUD first needs its visible bounds.
local g=love.graphics
local canvas
local function draw(first,second)
  g.setCanvas(canvas)
  g.origin()
  g.setScissor()
  g.setShader()
  g.setStencilTest()
  g.setColorMask(true,true,true,true)
  g.setColor(1,1,1,1)
  g.setBlendMode("replace")
  g.clear(0,0,0,0)
  g.draw(first.image,0,0)
  if second then g.draw(second.image,0,64) end
end
return function(first,second)
  canvas=canvas or g.newCanvas(64,128,{format="rgba8",dpiscale=1})
  g.push("all")
  local ok,err=pcall(draw,first,second)
  g.pop()
  if not ok then error(err) end
  local data=canvas:newImageData()
  local bytes=data:getString()
  data:release()
  local size=64*64*4
  return bytes:sub(1,size),second and bytes:sub(size+1)
end
