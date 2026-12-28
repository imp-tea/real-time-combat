-- Fit melee contact to the visible silhouette. Cache the front edge for
-- each pose and facing, shared across all attacks using that pose.
local rules,lib,cache=...
local policy=rules.policy
local seconds=lib.timebase.seconds_per_tick
local names={"S","SE","E","NE","N","NW","W","SW"}
local moves={}
for _,name in ipairs(policy.moves) do moves["MOVE_"..name]=true end
local min,max,floor=math.min,math.max,math.floor
local function round(x,n) return tonumber(string.format("%."..n.."f",x)) end
local function activeFrames(t,track,cue)
  local start,speed=t.charge_seconds or 0,t.body_speed or 1
  local tell=t.revision=="o_horn" and 0.6 or t.revision=="o_megahorn" and 0.45
  local release=start+(tell or max(0,cue/speed+(t.release_delay or 0)))
  local active=max(t.melee_active_seconds or lib.arena_rules.combat.melee_active_seconds,
                   t.lunge_seconds or 0,t.stream_seconds or 0)
  local count,interval=t.hit_count or 1,t.hit_interval or active
  local hits=t.revision=="comet" and min(2,count) or count
  local result={}
  for hit=1,hits do
    local begin=release+(hit-1)*interval
    local length=begin+(hit<hits and min(active,interval) or active)-begin
    local samples=max(1,math.ceil(length*480))
    for s=0,samples-1 do
      local age=begin+length*s/samples+1e-8
      local pose=max(0,age-start)
      if tell then
        pose=pose<tell and cue*pose/tell or cue+(pose-tell)*speed*(t.post_release_speed or 1)
      else
        if count>1 then pose=pose-min(count-1,floor(pose/interval))*interval end
        pose=pose*speed
        local recovery=release+(count-1)*interval
        if t.post_release_speed and age>=recovery then
          pose=max(0,release-start)*speed+(age-recovery)*speed*t.post_release_speed
        end
      end
      local tick=max(0,pose/seconds)
      for i,f in ipairs(track.frames) do
        if tick<f.duration_ticks or i==#track.frames then result[i]=true;break end
        tick=tick-f.duration_ticks
      end
    end
  end
  return result
end
return function(body)
  local image,outlines=nil,{}
  local function outline(f)
    if outlines[f.native_pose_id] then return outlines[f.native_pose_id] end
    if not image then
      image=love.image.newImageData(love.filesystem.newFileData(cache.read(body.image),body.image))
    end
    local left,top,w,h=unpack(f.rect)
    local rows={}
    -- A linear projection can only be maximized at one end of each scanline.
    -- Read the alpha channel just once per pose, across all angles and moves.
    for v=0,h-1 do
      local lo,hi=w,-1
      for u=0,w-1 do
        local _,_,_,a=image:getPixel(left+u,top+v)
        if a>=0.5 then lo,hi=min(lo,u),u end
      end
      if hi>=0 then rows[#rows+1]={lo+0.5-f.origin[1],hi+0.5-f.origin[1],v+0.5-f.origin[2]} end
    end
    outlines[f.native_pose_id]=rows
    return rows
  end
  local function front(f,x,y,ox,oy)
    local edge=-math.huge
    local side=x<0 and 1 or 2
    for _,row in ipairs(outline(f)) do edge=max(edge,(row[side]+ox)*x+(row[3]+oy)*y) end
    return edge
  end
  return function(key,r,clip,scale)
    local override=rules.fit[r.id] or {}
    if not moves[key] or override.enabled==false then return end
    local t=r.adaptation
    local reach=t.range*(t.fixed_range and 1 or scale)
    local goal=reach+t.radius-policy.edge_inset_px
    local fit={version=1,blend_seconds=policy.blend_seconds,front_edge_px=round(goal,6),
      angle_step=math.rad(11.25),directions={},disabled_directions={}}
    for d,track in ipairs(clip.directions) do
      local config=(override.directions or {})[names[d]] or {}
      fit.disabled_directions[d]=config.enabled==false
      local a=(d-1)*math.pi/4
      local dx,dy=math.sin(a),math.cos(a)
      local factor=d%2==0 and 1/math.sqrt(2) or 1
      local active=activeFrames(t,track,r.release_events[d].ticks*seconds)
      local forward,peak,rows={},-math.huge,{}
      for i,f in ipairs(track.frames) do
        forward[i]=f.offset[1]*factor*dx+f.offset[2]*factor*dy
        if active[i] then peak=max(peak,forward[i]) end
        rows[i]={}
      end
      local cap=min(policy.max_correction_px,max(policy.minimum_limit_px,reach*policy.range_fraction_limit))
      if peak<2 then cap=min(cap,policy.no_lunge_limit_px) end
      for j,degrees in ipairs(policy.angle_samples_degrees) do
        local c,s=math.cos(math.rad(degrees)),math.sin(math.rad(degrees))
        local x,y=dx*c-dy*s,dx*s+dy*c
        local ref,extent,shift=math.huge,{},{}
        for i,f in ipairs(track.frames) do
          local ox,oy=f.offset[1]*factor,f.offset[2]*factor
          shift[i]=ox*x+oy*y
          extent[i]=front(f,x,y,ox,oy)
          if active[i] and forward[i]>=peak-0.5 then ref=min(ref,goal-extent[i]) end
        end
        if ref==math.huge then ref=0 end
        for i in ipairs(track.frames) do
          local weight=peak>=2 and max(0,min(1,forward[i]/peak)) or 1
          local need=active[i] and forward[i]>=peak-0.5 and goal-extent[i] or ref*weight
          local amount=max(-min(cap*weight,max(0,shift[i])),min(cap*weight,need))
          if extent[i]==-math.huge then amount=0 end
          local edited=(config.frames or {})[tostring(i)] or round(amount,4)
          rows[i][j]=config.enabled==false and 0 or round(edited+(config.add_px or 0),4)
        end
      end
      fit.directions[d]=rows
    end
    r.sprite_fit=fit
  end
end
