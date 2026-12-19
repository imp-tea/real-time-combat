-- Consume combat keys only while the field modal owns input. Menu navigation
-- and the native game's controls outside combat continue down the hook chain.
return function(Sim)
  local slots={"leftshoulder","rightshoulder","triggerleft","triggerright"}
  local keys={["1"]=1,["2"]=2,["3"]=3,["4"]=4,space="dodge",q="lock",e="cycle",
    ["["]="prev",["]"]="next",tab="switch",z="upItem",c="downItem",x="use",r="run",
    i="i",j="j",k="k",l="l",p="pause"}
  local pad={a="dodge",b="cycle",rightstick="lock",back="run",y="switch",x="use",
    dpleft="prev",dpright="next",dpup="upItem",dpdown="downItem"}
  for j,k in ipairs(slots)do pad[k]=j end
  local function event(s,e)
    if s.evolving or s.itemPartyOpen or s.captureFlow then return false end
    local key=e.key and keys[e.key] or pad[e.button or e.axis]
    s.keys,s.edges=s.keys or {},s.edges or {}
    if e.axis and not key then
      s.keys[e.axis]=math.abs(e.value)>.18 and e.value or 0
      if s.keys[e.axis]~=0 then s.keyboard=false end
      return false
    end
    if not key then
      if e.key and e.phase=="pressed" then s.keyboard=true end
      return false
    end
    local down=e.phase=="pressed" or (e.phase=="axis" and e.value>.35)
    if not down then s.keys[key]=nil end
    if not s.cut and (s.menu or s.learn[1]) and key~="pause" then return false end
    if down then
      s.keyboard=e.key~=nil
      if not s.keys[key] then s.edges[key]=true end
      s.keys[key]=true
    end
    return true
  end
  local function read(s,i,dt)
    local w,a=s.world,s.world.actors[1]
    local k,e=s.keys or {},s.edges or {}
    s.edges={}
    if e.lock then Sim.toggleLock(w,a) end
    if e.cycle then
      local start=a.lockTarget or a.selectedTarget or 1
      for j=1,#w.actors do
        local b=w.actors[(start+j-1)%#w.actors+1]
        if b.hp>0 and Sim.hostile(a,b) and Sim.trackable(b) then
          a.selectedTarget,a.lockTarget=b.id,b.id
          break
        end
      end
    end
    local function down(b)return i:isDown(b) and 1 or 0 end
    local mx=k.leftx or 0
    local my=k.lefty or 0
    if mx==0 then mx=down("right")-down("left") end
    if my==0 then my=down("down")-down("up") end
    local ax=(k.rightx or 0)+(k.l and 1 or 0)-(k.j and 1 or 0)
    local ay=(k.righty or 0)+(k.k and 1 or 0)-(k.i and 1 or 0)
    a.manualAim=ax*ax+ay*ay>.0324
    if a.manualAim then s.ax,s.ay=Sim.normalize(ax,ay)
    elseif mx~=0 or my~=0 then s.ax,s.ay=Sim.normalize(mx,my) end
    local attack
    for j,name in ipairs(slots)do
      s.held[name]=k[j] or false
      if (k[j] or e[j]) and a.moves[j] then attack=a.moves[j];s.choice=j end
    end
    if i:wasPressed("select") or not a.moves[s.choice] then
      for _=1,4 do
        s.choice=s.choice%4+1
        if a.moves[s.choice] then break end
      end
    end
    if i:isDown("a") or i:wasPressed("a") then attack=a.moves[s.choice];s.held[slots[s.choice]]=true end
    s.runTime=s.wild and k.run and s.runTime+dt or 0
    return {cursorX=ax,cursorY=ay,mx=mx,my=my,aimx=a.x+a.emitterX+s.ax*100,aimy=a.y+a.emitterY+s.ay*100,
      attack=attack,dodge=e.dodge or i:wasPressed("b"),run=s.runTime>=1,
      party=e.prev and -1 or e.next and 1,switch=e.switch,
      item=e.upItem and -1 or e.downItem and 1,use=e.use}
  end
  return {read=read,event=event}
end
