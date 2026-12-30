-- A presentation clock. The encounter returns before stepping any combat
-- systems while a transfer is active, including between recall and send-out.
local T={}
T.ink={1,.97,.69}
local function clamp(t) return math.max(0,math.min(1,t)) end
local function ease(t) t=clamp(t); return t*t*(3-2*t) end

function T.start(s,actor,trainer,mode,done,delay)
  assert(trainer and not s.transfer,"Overlapping Pokemon transfers")
  s.transfer={actor=actor,trainer=trainer,mode=mode,time=-(delay or 0),
    side=actor.x<trainer.x and -1 or 1,
    duration=mode=="send" and .9 or .7,done=done}
  s.attack,s.dodge=nil,nil
  -- Combat is frozen during transfer, so the next cast ID is the first
  -- move that can affect this appearance (also for a returning teammate).
  if mode=="send" then actor.firstIncomingCast=s.world.nextAttack end
  actor.withdrawn=nil
end

function T.update(s,dt)
  local transfer=s.transfer
  transfer.time=transfer.time+dt
  if transfer.mode=='send' and not transfer.cried and transfer.time>=transfer.duration*.65 then
    transfer.cried=true
    if s.audio then s.audio:cry(transfer.actor,'send') end
  end
  if transfer.time<transfer.duration then return end
  transfer.actor.withdrawn=transfer.mode=="recall"
  if transfer.mode=="send" and s.shinyAppearance then s.shinyAppearance.start(s,transfer.actor) end
  s.transfer=nil
  if transfer.done then transfer.done() end
end

function T.progress(transfer)
  local t=clamp(transfer.time/transfer.duration)
  return transfer.mode=="send" and t or 1-t
end

function T.pose(transfer)
  local t=T.progress(transfer)
  return {
    alpha=t>=.45 and 1 or 0,
    scale=.12+.88*ease((t-.45)/.20),
    tint=1-ease((t-.65)/.35),
    flash=t>=.4 and math.sin(math.pi*clamp((t-.4)/.6)) or 0,
  }
end

-- The control point bends the arc above the endpoints and slightly sideways
-- on vertical throws. Endpoints always follow actual trainer/sprite positions.
function T.point(ax,ay,bx,by,t,side)
  local dx,dy=bx-ax,by-ay
  local lift=math.min(44,20+math.sqrt(dx*dx+dy*dy)*.20)
  -- Bow away from the throwing hand so the trail clears the trainer's face.
  local bend=math.min(16,math.abs(dy)*.32)*side
  local cx,cy=(ax+bx)/2+bend,(ay+by)/2-lift
  local u=1-t
  return u*u*ax+2*u*t*cx+t*t*bx,u*u*ay+2*u*t*cy+t*t*by
end

function T.drawBeam(transfer,ax,ay,bx,by,sample)
  if transfer.time<0 then return end
  local t=T.progress(transfer)
  if t>.58 then return end
  local head=math.min(1,t/.45)
  local send=transfer.mode=="send"
  local tail=send and math.max(0,head-.85) or math.min(1,head+.85)
  local fade=1-ease((t-.45)/.13)
  if not send then fade=fade*ease(t/.08) end
  local g=love.graphics
  g.push("all")
  g.setLineStyle("rough")
  g.setLineJoin("bevel")
  local x,y=T.point(ax,ay,bx,by,head,transfer.side)
  -- Short throws can be just a few native pixels. Draw a connected path
  -- with a solid gold core so the terrain can't wash out the additive glow.
  local path={}
  for i=0,16 do
    local t=tail+(head-tail)*i/16
    local px,py=T.point(ax,ay,bx,by,t,transfer.side)
    path[#path+1],path[#path+2]=px,py
    if sample then sample(i+1,t,px,py) end
  end
  if head~=tail then
    g.setBlendMode("add")
    g.setColor(1,.75,.12,.18*fade)
    g.setLineWidth(6)
    g.line(path)
    g.setBlendMode("alpha")
    g.setColor(1,.62,.06,.84*fade)
    g.setLineWidth(3)
    g.line(path)
    g.setColor(1,1,.54,fade)
    g.setLineWidth(1)
    g.line(path)
  end
  g.setBlendMode("add")
  g.setColor(1,.85,.21,.25*fade); g.circle("fill",x,y,6)
  g.setBlendMode("alpha")
  g.setColor(1,.81,.12,fade); g.circle("fill",x,y,3)
  g.setColor(1,1,.82,fade); g.circle("fill",x,y,2)
  g.pop()
end

function T.drawFlash(pose,x,y,radius)
  if pose.flash<=0 then return end
  local g=love.graphics
  g.push("all")
  g.setBlendMode("add")
  local size=radius*(.6+.6*pose.flash)
  for i=4,1,-1 do
    g.setColor(1,.93,.55,.09*pose.flash)
    g.circle("fill",x,y,size*i/4)
  end
  g.setColor(1,.97,.72,.65*pose.flash)
  g.setLineWidth(1)
  g.ellipse("line",x,y+radius*.55,size,size*.35)
  for i=0,7 do
    local angle=i*math.pi/4
    local dx,dy=math.cos(angle),math.sin(angle)
    g.line(x+dx*size*.75,y+dy*size*.75,x+dx*size*1.25,y+dy*size*1.25)
  end
  g.pop()
end
return T
