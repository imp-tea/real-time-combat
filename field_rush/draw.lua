local mod,K,lib,emitters,flames,water=...
local g=love.graphics
local clips,images,quads={},{},{}
for _,body in pairs(lib.bodies) do for _,clip in ipairs(body.clips)do clips[clip.id]=clip end end
local tick=lib.timebase.seconds_per_tick
local function sprite(clip,dir,time,x,y,loop,shiny,scale)
  if not clip then return end
  local frame=K.poses.frameAt(clip,dir,time,tick,loop)
  local r=frame.rect
  local path=shiny and clip.image:gsub("/body/","/shiny/") or clip.image
  if not images[path] then
    images[path]=mod.assets:image(path)
    images[path]:setFilter("nearest","nearest")
  end
  local img=images[path]
  local key=path..":"..table.concat(r,",")
  quads[key]=quads[key] or g.newQuad(r[1],r[2],r[3],r[4],img:getDimensions())
  g.setColor(1,1,1)
  g.draw(img,quads[key],math.floor(x+frame.offset[1]*(scale or 1)-frame.origin[1]),
    math.floor(y+frame.offset[2]*(scale or 1)-frame.origin[2]))
end
local ink={.065,.11,.18,.95}
local white={1,1,.94}
local gold={1,.81,.33}
local aqua={.41,.95,.84}
local red={1,.48,.4}
local dim={.17,.24,.3}
local function rect(x,y,w,h,c)
  g.setColor(c);g.rectangle("fill",x,y,math.floor(w),h)
end
local font
local function text(x,y,label,c)
  g.setColor(c or white);g.print(label,x,y)
end
local function panel(x,y,width,height)
  rect(x+2,y,width-4,1,ink);rect(x,y+1,width,height-2,ink);rect(x+2,y+height-1,width-4,1,ink)
end
local function hud(w,a,x,tint)
  panel(x,3,114,30)
  rect(x+2,6,2,7,tint)
  text(x+7,4,a.label)
  text(x+91,4,"L"..a.battler.mon.level,gold)
  rect(x+5,15,73,4,dim)
  rect(x+5,15,73*a.hp/a.maxHP,4,a.hp<=a.maxHP*.25 and red or aqua)
  rect(x+5,20,73,2,dim)
  rect(x+5,20,73*a.stamina/100,2,gold)
  local h=a.hp.."/"..a.maxHP
  text(x+110-font:getWidth(h),13,h)
  text(x+5,22,a.passiveName,w.passiveCue(a)=="triggered" and gold or tint)
end
local function body(w,a)
  g.setColor(.09,.15,.21,.44)
  g.ellipse("fill",a.x,a.y,10,3)
  local clip,time,loop,dir=K.poses.select(a,lib,clips)
  sprite(clip,dir or a.facing,time,a.x,a.y,loop,a.shiny,K.poses.bodyOffsetScale(a,lib,clip,dir or a.facing))
end
return function(s)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  g.push("all")
  if not font then font=g.newFont(9);font:setFilter("nearest","nearest") end
  g.setFont(font)
  s.surfaces:draw(0,0)
  if a.y<b.y then body(w,a);body(w,b) else body(w,b);body(w,a) end
  for _,p in ipairs(w.projectiles) do
    local t=K.sim.config(lib.moves[p.key])
    local clip=lib.effects[t.projectile_variant or tostring(t.projectile)]
    local x,y,progress=emitters.projectilePosition(w,p,t,K.sim)
    local stream=water.projectile(p)
    if stream then
      g.push("all")
      water.drawShot(p,stream,x,y,progress)
      g.pop()
    elseif not flames.profile(p) then
      if clip then
        local age,loop=K.poses.projectilePlayback(clip,p,t,tick)
        sprite(clip,p.facing,age,x,y,loop)
      else
        g.setColor(gold);g.circle("fill",x,y,3)
        g.setColor(white);g.circle("fill",x,y,1.5)
      end
    end
  end
  flames.collect(s,function(x,y,paint)
    g.push("all");paint(x,y);g.pop()
    return {}
  end)
  for _,e in ipairs(w.effects) do
    sprite(lib.effects[tostring(e.id)],e.facing,e.age*(e.playbackSpeed or 1),e.x,e.y,false,false,e.offsetScale)
  end
  if s.hitLag>0 then
    local x,y=(a.x+b.x)/2,(a.y+b.y)/2-9
    g.setColor(gold);g.circle("fill",x,y,6)
    g.setColor(white);g.circle("fill",x,y,3)
  end
  hud(w,a,4,aqua)
  hud(w,b,122,red)
  panel(4,136,232,22)
  local key=a.moves[s.choice]
  local name=key:match("MOVE_(.*)"):gsub("_"," ")
  local cost=math.ceil(w.cost(a,key))
  text(9,136,"A  "..name,white)
  text(111,136,cost.." STA",gold)
  text(157,136,"B  DODGE",aqua)
  text(9,147,"SEL  MOVE",aqua)
  text(137,147,"START  OPTIONS",white)
  if s.menu then
    panel(23,94,194,36)
    text(34,98,"<  "..s.menu[s.cursor].label.."  >",gold)
    text(34,113,"A  CHOOSE         B  BACK",white)
  end
  if s.learn[1] then
    local q=s.learn[1]
    local pokemon=require("src.core.game3.pokemon")
    panel(16,83,208,48)
    text(23,87,pokemon.name(q.mon.species).." learns "..q.name,gold)
    local option=q.slot==5 and "Skip" or "Replace "..pokemon.moveName(q.mon.moves[q.slot])
    text(23,102,"<  "..option.."  >",aqua)
    text(23,115,"A  CHOOSE       B  SKIP",white)
  elseif w.winner or s.notice then
    panel(66,108,108,15)
    text(73,110,s.notice or (w.winner==1 and "Foe fainted" or "Fainted"),gold)
  end
  g.pop()
end
