-- The stock engine routes the same stack layer through a separate menu in
-- Ruby/Sapphire and through a skin in Emerald. Wrap the final renderer and
-- input owner so page turns and native move-selection callbacks stay native.
local mod,runtime,current,with=...
local Screens=require("src.ui.game3.screens")
local Summary=require("src.ui.game3.summary_menu")
local Stack=require("src.ui.game3.stack")
local Pokemon=require("src.core.game3.pokemon")
local profile=require("src.core.game3.profile").active()
local rs=profile.font.nativeLayout=="rs"
local hoenn=profile.family=="rse"
local screen=Screens.get("summary",current())
local skin=Screens.skin("summary",current())
local ui=skin or screen
local draw,input=ui.draw,ui.handleInput
local g=love.graphics
local owner,selected,page
local function ready(painting)
  if not screen.open or screen._page~=Summary.PAGE_MOVES then return end
  local session=current()
  local layer=Stack.top()
  if not session or not layer or layer.mod~=screen or screen._playerState~=session then return end
  local battle=mod.exports.active
  if battle and not battle.choosingReplacement then return end
  local party=battle and battle.party or session.party
  -- Forced selection builds a display-order array, but retains the actual
  -- party members. Ordinary editable screens must own the whole party.
  if not battle and screen._party~=party then return end
  if require("src.core.game3.battle").isActive() then return end
  if rs then
    if screen._state~="normal" or screen._mode~=0 or not screen._bodyReady
        or screen._pane or screen._opts.linkBusy then return end
    if not painting and (screen._pageTask or screen._reload or screen._fade) then return end
  else
    if screen._enemyParty or screen._context~="party"
        or (screen._mode and screen._mode~="party") then return end
    local slide=screen._slide
    if slide.active and (not painting or not skin and slide.frame<screen.FLIP_TIMING.page.text) then return end
    if skin and skin.page(screen)~=skin.PAGE.BATTLE_MOVES then return end
  end
  local mon=party[screen._cursor]
  if not mon or screen._party[screen._cursor]~=mon or not mon.personality or Pokemon.isEgg(mon) then return end
  local book=runtime().book
  if layer~=owner or mon~=selected or book.currentTab~=ready then
    owner,selected=layer,mon
    page=book.pageFor(session,mon,battle and "view" or nil,true)
    book.currentTab=ready
  end
  return page
end

function ui.handleInput(keys,...)
  local p=keys and ready()
  if p and p.handleInput(keys) then return end
  return input(keys,...)
end

local function repaint(x,y,w,h,paint,...)
  g.push("all")
  local l,t=g.transformPoint(x,y)
  local r,b=g.transformPoint(x+w,y+h)
  g.intersectScissor(l,t,r-l,b-t)
  paint(...)
  g.pop()
end
local function kanto(header)
  local Chrome=require("src.ui.game3.summary_chrome")
  local shiny=require("src.core.game3.summary_data").isShiny(selected)
  Chrome.drawBg3("info",shiny)
  Chrome.drawLayer("moves",0,shiny)
  if header then require("src.ui.game3.pokedex_chrome").drawControlInfo(page.controls(),236,1) end
end
local function emerald()
  local kit=require("src.ui.game3.rse.scene_kit")
  local layer=kit.manifest("rse/summary").layers.battle_moves
  g.setColor(1,1,1,1)
  g.draw(kit.image(layer.png),0,0)
end
function ui.draw(...)
  local p=ready(true)
  if not p then return draw(...) end
  if rs then
    -- Replace the PP rows before the native fade covers the whole page.
    with(screen,"_hardwareY",0,with,screen,"_bodyReady",false,draw,...)
    p.draw()
    if screen._hardwareY then
      g.setColor(0,0,0,screen._hardwareY/16)
      g.rectangle("fill",0,0,240,160)
      g.setColor(1,1,1,1)
    else require("src.ui.game3.rse.scene_kit").drawFade(screen._pal) end
    return
  end
  draw(...)
  if hoenn then
    repaint(80,32,160,64,emerald)
  else
    repaint(120,16,120,144,kanto)
    repaint(153,0,87,16,kanto,true)
  end
  p.draw()
end
