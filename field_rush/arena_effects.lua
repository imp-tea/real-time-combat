-- Court mechanisms run only on simulation ticks. Both teams see the same
-- telegraph and use the normal collision, cover and surface rules.
local function live(a)
  return a.hp>0 and not a.withdrawn and not a.teleport and not a.toss
end
local function open(w,sim,x,y,r)
  if sim.wallTime(w,x,y,0,0,r) then return false end
  for _,a in ipairs(w.actors) do
    if live(a) and (x-a.x)^2+(y-a.y)^2<(r+a.r+2)^2 then return false end
  end
  return true
end
local function portal(w,sim,pad,dest)
  for _,a in ipairs(w.actors) do
    if live(a) and not a.attack and not a.dodge and (a.padReady or 0)<=w.time
        and (a.x-pad.x)^2+(a.y-pad.y)^2<=10^2 and open(w,sim,dest.x,dest.y,a.r) then
      a.x,a.y,a.padReady=dest.x,dest.y,w.time+1
      a.padExit=dest
    end
  end
end
local function fire(s,sim,pad)
  local w,e,x,y=s.world,pad.kind,pad.x,pad.y
  if e=="sand" then s.surfaces:depositSand(x,y,23,false);return end
  if e=="poison" then s.surfaces:depositSludge(x,y,15);return end
  if e=="steam" then s.surfaces:wet(x,y,20);s.surfaces:steam(x,y,8) end
  if e=="orbit" then
    if open(w,sim,x,y,12) then
      w.solidBodies[#w.solidBodies+1]={x=x,y=y,r=11,material="ice",breakable=true,
        life=2.6,remaining=2.6,expiresAt=w.time+2.6,hp=2,maxHp=2}
      w.coverRevision=(w.coverRevision or 0)+1
    end
    return
  end
  for _,a in ipairs(w.actors) do
    local dx,dy=a.x-x,a.y-y
    if live(a) and dx*dx+dy*dy<19^2 and not sim.dodgeInvulnerable(w,a)
        and not sim.wallTime(w,x,y,dx,dy,0) then
      if e=="fire" then sim.periodicDamage(w,a,a,4,"Vent")
      elseif e=="steam" then
        local nx,ny=sim.normalize(dx,dy)
        sim.sweepBody(w,a,nx*20,ny*20,false)
      else
        a.stamina=math.max(0,a.stamina-14)
        sim.event(w,"tick",a,"Shock",a.x,a.y-20)
      end
    end
  end
end
return function(s,sim,dt)
  local w,t=s.world,s.ground.layout
  if not t.effect then return end
  if t.effect=="wind" or t.effect=="current" then
    local dx=(math.floor(w.time/4)%2==0 and 1 or -1)*dt
    for _,a in ipairs(w.actors) do
      if live(a) and not a.dodge and not a.attack then
        if t.effect=="wind" then sim.sweepBody(w,a,dx*8,0,false)
        elseif a.waterTerrain==1 then sim.sweepBody(w,a,dx*17,0,false) end
      end
    end
  end
  for i,pad in ipairs(t.pads) do
    if pad.kind=="warp" then
      for _,a in ipairs(w.actors) do
        if a.padExit==pad then
          if (a.x-pad.x)^2+(a.y-pad.y)^2>14^2 then a.padExit=nil
          else a.padReady=w.time+.25 end
        end
      end
      portal(w,sim,pad,t.pads[i%2==1 and i+1 or i-1])
    else
      local period=pad.kind=="pulse" and 4 or 6
      local phase=(w.time+(i<=2 and 0 or period/2))%period
      pad.power=math.max(0,phase-period+1)
      if pad.last and phase<pad.last then fire(s,sim,pad) end
      pad.last=phase
    end
  end
end
