-- Evaluate only the opening neighbourhood. A connected route may span
-- thousands of tiles, but an exit several screens away cannot save a dodge.
local S={fieldCutoff=70,arenaCutoff=73}
-- A marginal field can keep the fight on the map. A generated arena can
-- simply be rerolled, so keep the higher bar for those layouts.
function S.accepts(report,cutoff)
  return report.score>=cutoff and report.dodges>=3 and report.lanes>=1
end
-- Every bottleneck must lie on the first path. Remove each interior
-- cell in turn and check whether a second approach still exists.
local function alternatives(graph,parents,start,goal)
  local skip=parents[goal]
  while skip and skip~=start do
    local queue,visited,head={start},{[start]=true,[skip]=true},1
    while not visited[goal] and head<=#queue do
      for _,nextId in ipairs(graph[queue[head]]) do
        if not visited[nextId] then
          visited[nextId]=true;queue[#queue+1]=nextId
        end
      end
      head=head+1
    end
    if not visited[goal] then return false end
    skip=parents[skip]
  end
  return true
end

local function localWalls(w,left,top,right,bottom)
  local probe={w=w.w,h=w.h,walls={},solidBodies=w.solidBodies}
  for _,wall in ipairs(w.walls) do
    if wall.x<=right and wall.y<=bottom and wall.x+wall.w>=left and wall.y+wall.h>=top then
      probe.walls[#probe.walls+1]=wall
    end
  end
  return probe
end

local function directions(probe,x,y,r,len,sim,ground)
  local dodge,lanes,axes=0,0,{}
  for j=0,7 do
    local dx,dy=math.cos(j*math.pi/4),math.sin(j*math.pi/4)
    if not ground.walkBlocked(probe,x,y,dx*len,dy*len,r,sim) then
      dodge=dodge+1;axes[j%4]=true
    end
    if not sim.wallTime(probe,x,y,dx*72,dy*72,1) then lanes=lanes+1 end
  end
  local turns=0
  for _ in pairs(axes) do turns=turns+1 end
  return dodge,lanes,turns
end

-- Re-rank reachable landings within three tiles of each original spot.
-- The extra cost is in squared pixels, like the normal formation targets.
-- Every chosen formation still has to pass the full field assessment.
function S.nearby(w,sim,ground)
  local probes={}
  local len=w.rules.dodge.distance
  return function(a,x,y,score)
    if (x-a.x)^2+(y-a.y)^2>48^2 then return end
    for _,b in ipairs(w.actors) do
      if not b.withdrawn and b.team~=a.team and (x-b.x)^2+(y-b.y)^2<32^2 then return end
    end
    if not probes[a] then
      local d=48+math.max(72,len)+a.r
      probes[a]=localWalls(w,a.x-d,a.y-d,a.x+d,a.y+d)
    end
    local dodge,lanes=directions(probes[a],x,y,a.r,len,sim,ground)
    if dodge<3 or lanes<1 then return end
    return score+math.max(0,5-dodge)*24^2+math.max(0,3-lanes)*16^2
  end
end

function S.rate(stage,w,sim,ground)
  local team=w.actors
  local n=#team
  local cols=stage.columns
  local ax,ay=math.floor(team[1].x/16),math.floor(team[1].y/16)
  local radius=0
  for _,a in ipairs(team) do radius=math.max(radius,a.r) end
  -- Exclude distant route walls from the hundreds of short sweeps below.
  local margin=math.max(72,w.rules.dodge.distance)+radius+16
  local left,right=ax*16-128-margin,ax*16+128+margin
  local top,bottom=ay*16-96-margin,ay*16+96+margin
  local probe=localWalls(w,left,top,right,bottom)
  local function clear(x,y,dx,dy,r)
    return not ground.walkBlocked(probe,x,y,dx,dy,r,sim)
  end
  local function reachable(x,y)
    if x<0 or y<0 or x>=cols or y>=stage.rows or math.abs(x-ax)>8 or math.abs(y-ay)>6 then return false end
    return stage.passable[y*cols+x]
  end
  local start=ay*cols+ax
  local queue,seen={start},{[start]=true}
  local graph,parents,steps={},{},{1,-1,cols,-cols}
  local head,room=1,0
  while head<=#queue do
    local k=queue[head];head=head+1
    local x,y=k%cols,math.floor(k/cols)
    local exits={}
    graph[k]=exits
    for _,d in ipairs(steps) do
      local id=k+d
      local nx,ny=id%cols,math.floor(id/cols)
      if math.abs(nx-x)<=1 and reachable(nx,ny) and
          clear(x*16+8,y*16+8,(nx-x)*16,(ny-y)*16,radius) then
        exits[#exits+1]=id
        if not seen[id] then seen[id]=true;parents[id]=k;queue[#queue+1]=id end
      end
    end
    if #exits>=3 then room=room+1 end
  end
  local minDodge,minLanes,gap=8,8,math.huge
  local report={area=#queue,room=room,actors=n}
  local function reject(reason)
    report.reason=reason;report.score=0
    return report
  end
  for i,a in ipairs(team) do
    local goal=math.floor(a.y/16)*cols+math.floor(a.x/16)
    if not seen[goal] then return reject("separated") end
    if not alternatives(graph,parents,start,goal) then return reject("bottleneck") end
    if not clear(a.x,a.y,0,0,a.r) then return reject("blocked") end
    for j=1,i-1 do
      local b=team[j]
      local distance=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
      if distance<a.r+b.r+4 then return reject("crowded") end
      if a.team~=b.team then gap=math.min(gap,distance) end
    end
    local dodge,lanes,turns=directions(probe,a.x,a.y,a.r,w.rules.dodge.distance,sim,ground)
    if turns<2 then return reject("corridor") end
    minDodge,minLanes=math.min(minDodge,dodge),math.min(minLanes,lanes)
  end
  report.dodges,report.lanes,report.gap=minDodge,minLanes,gap
  local target=79+18*(n-2)
  if #queue<target*.6 or room<target*.36 then return reject("enclosed") end
  if gap<32 then return reject("point blank") end
  report.score=math.floor(30*math.min(1,#queue/target)+25*math.min(1,room/(target*.8))
    +25*math.min(1,minDodge/5)+12*math.min(1,minLanes/4)+8*math.min(1,gap/64))
  report.ok=S.accepts(report,stage.layout and S.arenaCutoff or S.fieldCutoff)
  report.reason=report.ok and "open" or "limited movement"
  return report
end
return S
