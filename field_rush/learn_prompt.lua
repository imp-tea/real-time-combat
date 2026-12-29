-- Draw in native pixels. The battle queue owns input and completion, so this
-- never opens or dismisses a message belonging to the trainer's script.
local Font,bindings=...
local Pokemon=require("src.core.game3.pokemon")
local Window=require("src.ui.game3.window")
local rs=require("src.core.game3.profile").active().font.nativeLayout=="rs"
local icons=bindings.icons
local function label(value,x,y,width,colors)
  Font.draw(value,x,y,{small=Font.measure(value)>width,colors=colors or Font.COLOR.NORMAL})
end
return function(s,q)
  local name=Pokemon.displayMonName(q.mon)
  Window.dialogueFrame()
  if q.key then
    label(name.." learned "..q.name.."!",14,120,212)
    label("Choose a battle button.",14,136,212)
    q.buttons=q.buttons or s.learnNames(s.session,q.mon)
  else
    label(name.." can learn "..q.name..".",14,120,212)
    label(q.hm and "HM moves can't be forgotten." or "Replace a move that uses PP?",14,136,212)
  end

  Window.stdFrame(Window.template(13,2,15,10))
  for i=1,5 do
    local y=16+16*(i-1)
    if i==5 then
      label(q.key and "Keep for later" or "Don't learn",117,y,106)
    elseif q.key then
      icons.draw(icons.action(bindings.slots[i],s.keyboard,true),116,y+2,18)
      label(q.buttons[i],139,y,84)
    else
      local id=Pokemon.moveIdAt(q.mon,i)
      label(Pokemon.moveName(id),116,y,82)
      if Pokemon.isHmMove(id) then label("HM",202,y,20,Font.COLOR.BLUE) end
    end
  end
  local top=16+(q.slot-1)*16
  if rs then
    require("src.ui.game3.rs.menu_cursor").draw(104,top,120)
  else
    Window.cursorPx(105,top)
  end
end
