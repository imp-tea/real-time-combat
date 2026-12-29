-- Consume combat keys only while the field modal owns input. Menu navigation
-- and the native game's controls outside combat continue down the hook chain.
return function(Sim,bindings,hold,controls)
  local slots=bindings.slots
  local pad={a="dodge",b="cycle",rightstick="lock",back="run",y="switch",x="use",start="pause",
    dpleft="prev",dpright="next",dpup="upItem",dpdown="downItem"}
  for j,k in ipairs(slots)do pad[k]=j end
  local function event(s,e)
    if s.returnPan then return true end
    if s.evolving or s.choosingReplacement or s.itemPartyOpen or s.captureFlow then return false end
    local physical=e.key or e.button or e.axis
    local action=bindings.battle(physical,not e.key)
    local key=pad[action] or action and action:match("^key_(.+)$")
    if (s.introPrompt or s.cut or s.tutorial or s.ball or s.lossText) and (e.key=="z" or e.button=="a") then
      key="dodge"
    end
    s.keys,s.edges=s.keys or {},s.edges or {}
    if e.axis and not key then
      s.keys[e.axis]=math.abs(e.value)>.18 and e.value or 0
      if s.keys[e.axis]~=0 then
        s.keyboard=false
        if math.abs(s.keys[e.axis]-(s.axesAtPause and s.axesAtPause[e.axis] or 0))>.25 then s.clock:set("selector",nil) end
      end
      return false
    end
    if not key then
      if e.key and e.phase=="pressed" then s.keyboard=true end
      return false
    end
    local down=e.phase=="pressed" or (e.phase=="axis" and e.value>.35)
    if not down then
      s.keys[key]=nil
      if key=="use" and hold.poll(s,s.item,s.slot,true) then s.edges.confirmed=true end
    end
    if not s.cut and s.learn[1] then
      if down then s.keyboard=e.key~=nil end
      return false
    end
    if not s.cut and s.menu and key~="pause" then return false end
    if down then
      s.keyboard=e.key~=nil
      if not s.keys[key] and not e.isrepeat then
        if hold.interrupts[action] then s.itemHold=nil end
        if type(key)=="number" then controls.pressed(s,key) end
        if key=="use" and s.holdToUse and not (s.lesson or s.cut or s.tutorial or s.transfer or s.ball or s.introPrompt) then
          hold.begin(s,s.game,s.item,s.slot,not e.key)
        else s.edges[key]=true end
      end
      s.keys[key]=true
    end
    return true
  end
  -- Both B and a knockout advance in actor order, skipping allies and
  -- opponents that cannot currently be tracked.
  local function cycle(s)
    local w,a=s.world,s.world.actors[1]
    if w.winner or a.hp<=0 or a.withdrawn then return end
    local start=a.lockTarget or a.selectedTarget or 1
    for j=1,#w.actors do
      local b=w.actors[(start+j-1)%#w.actors+1]
      if Sim.canLock(w,a,b) then
        a.suspendedLock,a.phaseLock,s.reacquireTarget=nil,nil,nil
        a.selectedTarget,a.lockTarget=b.id,b.id
        Sim.faceTarget(w,a)
        return
      end
    end
  end
  local function read(s,i,dt)
    local w,a=s.world,s.world.actors[1]
    local k,e=s.keys or {},s.edges or {}
    s.edges={}
    if e.pause then
      s.clock:set("selector",nil)
      s.clock:set("pause",not s.clock.rates.pause and 0 or nil)
      return {paused=true}
    end
    if e.confirmed or hold.poll(s,s.item,s.slot) then e.use=true end
    local selecting=e.prev or e.next or e.upItem or e.downItem
    if selecting then
      s.axesAtPause={leftx=k.leftx,lefty=k.lefty,rightx=k.rightx,righty=k.righty}
    elseif e.use or e.switch then
      s.clock:set("selector",nil)
      s.clock:set("pause",nil)
    elseif s.clock.rates.pause then return {paused=true}
    elseif s.clock.rates.selector then
      if not (next(e) or i:wasPressed("a") or i:wasPressed("b")) then return {paused=true} end
      s.clock:set("selector",nil)
    end
    if e.lock then s.reacquireTarget=nil;Sim.toggleLock(w,a) end
    if e.cycle or s.reacquireTarget then cycle(s) end
    local function down(b)return i:isDown(b) and 1 or 0 end
    local mx=k.leftx or 0
    local my=k.lefty or 0
    if mx==0 then mx=(k.d or k.right) and 1 or (k.a or k.left) and -1 or down("right")-down("left") end
    if my==0 then my=(k.s or k.down) and 1 or (k.w or k.up) and -1 or down("down")-down("up") end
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
    s.runTime=s.wild and not s.birch and k.run and s.runTime+dt or 0
    return {cursorX=ax,cursorY=ay,mx=mx,my=my,aimx=a.x+a.emitterX+s.ax*100,aimy=a.y+a.emitterY+s.ay*100,
      attack=attack,dodge=e.dodge or i:wasPressed("b"),run=s.runTime>=(w.escapeHold and w.escapeHold(a) or 1),
      party=e.prev and -1 or e.next and 1,switch=e.switch,
      item=e.upItem and -1 or e.downItem and 1,use=e.use}
  end
  return {read=read,event=event,cycle=cycle}
end
