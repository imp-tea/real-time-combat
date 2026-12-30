-- Real casts on Route 1 in a disposable FireRed profile. The two sites
-- use the same spacing, with the caster behind trees at the second site.
return function(game,U,out)
  local Bridge=require("src.core.game3.battle_bridge")
  local pipes=require("src.render.Pipelines")
  local session=game.session
  assert(session.map=="FR_ROUTE_1" and pipes.worldPipeline()=="papermon:hd")
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  -- Species, move, ticks after release. Also sample the wind-up of
  -- delayed attacks and the frame on which Teleport hides its user.
  local moves={
    {74,"EARTHQUAKE",13},{74,"MAGNITUDE",12},{68,"SEISMIC_TOSS",9},
    {50,"DIG",6},{16,"FLY",6},{7,"DIVE",6},{63,"TELEPORT",7},
    {1,"VINE_WHIP",9},{95,"BIND",9},{25,"DOUBLE_TEAM",23},{122,"SUBSTITUTE",15},
    {7,"SURF",13},{7,"RAIN_DANCE",20},{7,"HAIL",30},{74,"SANDSTORM",23},
    {92,"CONFUSE_RAY",30},{25,"THUNDER_WAVE",31},{63,"PSYCHIC",6},{74,"EXPLOSION",9},
  }

  -- Isolate individual draw records from particles, camera shake and
  -- hit flashes. A ripple drawn on a transparent layer changes no pixels.
  local function samples(s,field)
    local c=s.paintCamera
    local ctx={game=game,width=c.width,height=c.height,vw=s.fieldCanvas.width,vh=s.fieldCanvas.height}
    local collect=s.frame.collectActors
    local function pixels(enabled)
      s.frame.collectActors=function(list,...)
        collect(list,...)
        for i=#list,1,-1 do
          if not enabled or not list[i][field] then table.remove(list,i) end
        end
      end
      local data=assert(pipes.drawWorld("papermon:hd",ctx)):newImageData()
      s.frame.collectActors=collect
      return data
    end
    local base,effect=pixels(false),pixels(true)
    local changed=0
    for y=0,c.height-1,4 do for x=0,c.width-1,4 do
      if math.abs(base:getPixel(x,y)-effect:getPixel(x,y))>.02 then changed=changed+1 end
    end end
    base:release();effect:release()
    print("Samples changed",field,changed)
    return changed
  end

  local function one(row,site,x,y)
    local dex,name,tick=unpack(row)
    print("Staging",name,site);io.stdout:flush()
    session.party[1].hp=session.party[1].maxHp
    require("src.core.game3.rng").SeedRng(0x2026)
    assert(Bridge.startWild(nil,game,{species=dex,level=45},{}))
    local s=assert(out.active)
    local w,stage=s.world,s.ground
    local a,b=w.actors[1],w.actors[2]
    local key=string.format("%03d:MOVE_%s",dex,name)
    assert(w.library.moves[key],key)
    local function place(f,col)
      assert(stage.passable[(y-stage.oy/16)*stage.columns+col-stage.ox/16])
      f.x,f.y=(col+.5)*16-stage.ox,(y+.5)*16-stage.oy
    end
    -- Keep the simulation's normal attack, targeting and release logic.
    local before=w.beforeActorStep
    local cast,go,dodge
    w.beforeActorStep=function(actor,input,dt)
      for k in pairs(input) do input[k]=nil end
      if actor==b and go then
        input.aimx,input.aimy=a.x,a.y-8
        if not cast then input.attack=key end
        if dodge then input.dodge,input.mx,input.my=true,1,0 end
      end
      before(actor,input,dt)
    end
    for i=1,360 do
      if w.time>0 then break end
      if s.introPrompt then game:keypressed("z");U.wait(3);game:keyreleased("z");U.wait(3)
      else U.wait(2) end
    end
    assert(w.time>0 and s.paintCamera.paper)
    place(b,x);place(a,x+(name=="SEISMIC_TOSS" and 1 or 3));b.facing,a.facing=2,6
    b.lockTarget,b.moves[1]=a.id,key
    s.age=s.age+5;go=true
    local function shot(tag)
      local file=("%s/%s-%s%s.png"):format(os.getenv("RTB_OUT"),name:lower(),site,tag or "")
      assert(U.still(game,file))
      assert(not s.failed and s.paintCamera.paper and s.paintCamera.depth,file)
    end
    for i=1,150 do
      U.wait(1)
      cast=cast or b.attack
      assert(cast and cast.key==key,key)
      if i==12 and (name=="DIG" or name=="DIVE" or name=="FLY" or name=="PSYCHIC") then shot("-start") end
      if cast.released or cast.age>=cast.release or b.attack~=cast then break end
      assert(i<150,"cast never released")
    end
    if name=="TELEPORT" then assert(b.teleport);shot("-vanish") end
    if name=="SEISMIC_TOSS" then
      for i=1,90 do
        if #s.vfx.ground>0 then break end
        U.wait(1)
      end
      assert(s.vfx.ground[1] and s.vfx.ground[1].slam,"no landing")
    end
    U.wait(tick)
    shot()
    local visible
    if name=="EARTHQUAKE" or name=="MAGNITUDE" or name=="SEISMIC_TOSS" then
      assert(#s.vfx.ground>0)
      if site=="open" then assert(samples(s,"wave")>20,"missing terrain displacement") end
    elseif name=="VINE_WHIP" or name=="BIND" then
      assert(#(name=="BIND" and w.bindLinks or w.vines)>0)
      visible=samples(s,"rayX")
    elseif name=="DOUBLE_TEAM" then
      assert(b.statuses.decoy)
      dodge=true;U.wait(7)
      assert(#w.trails>0);shot("-dodge")
    elseif name=="SUBSTITUTE" then assert(b.substitute)
    elseif name=="RAIN_DANCE" then assert(w.weather.name=="rain")
    elseif name=="HAIL" then assert(w.weather.name=="hail")
    elseif name=="CONFUSE_RAY" then assert(a.statuses.confuse and s.frame.fieldEffect)
    elseif name=="THUNDER_WAVE" then assert(a.statuses.stun)
    end
    s.finish("run");U.wait(80)
    assert(not out.active and not s.failed)
    return visible
  end
  for _,row in ipairs(moves) do
    local open=one(row,"open",12,21)
    local trees=one(row,"trees",9,24)
    if open then assert(open>20 and trees<open*.8,"missing tether or canopy mask") end
  end
  print("PASS Papermon attacks",#moves*2)
end
