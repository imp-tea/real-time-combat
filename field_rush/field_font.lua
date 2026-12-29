-- RTC's small labels are laid out on the Kanto baseline. Ruby/Sapphire
-- have four extra blank rows at the top of their native small glyphs.
local native=require("src.ui.game3.frlg_font")
if require("src.core.game3.profile").active().font.nativeLayout~="rs" then return native end
local font=setmetatable({},{__index=native})
function font.draw(text,x,y,opts)
  return native.draw(text,x,y-(opts and opts.small and 4 or 0),opts)
end
-- The Kanto extended Lv glyph isn't in the R/S character sheet.
function font.advance(id,opts)
  if id==native.CHAR_LV_2 then return native.measure("Lv",opts) end
  return native.advance(id,opts)
end
function font.drawGlyph(id,x,y,opts)
  if id==native.CHAR_LV_2 then
    font.draw("Lv",x,y,opts)
    return font.advance(id,opts)
  end
  return native.drawGlyph(id,x,y-(opts and opts.small and 4 or 0),opts)
end
return font
