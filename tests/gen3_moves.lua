-- Exercise each new field recipe on its actual PMD body. The two actors
-- keep the fixture's stats, so this checks delivery and rendering, not balance.
return function(game,s,U)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  local x,y=a.x,a.y
  local kernel=assert(love.filesystem.load("mods/field_rush/kernel.lua"))()
  for id,scale in pairs(w.library.rescueScales) do kernel["data.species_scales"][tonumber(id)]=scale end
  -- Use a neutral target in this part so Psychic hits can land.
  b.battler.type1,b.battler.type2=0,0
  local actions={
    "257:BLAZE_KICK","260:MUDDY_WATER","367:WHIRLPOOL","296:ARM_THRUST",
    "335:CRUSH_CLAW","331:NEEDLE_ARM","336:POISON_TAIL","296:SMELLINGSALT",
    "261:HOWL","313:TAIL_GLOW","287:SLACK_OFF","300:HEAL_BELL",
    "327:TEETER_DANCE","315:GRASSWHISTLE","274:EXTRASENSORY","363:ICE_BALL",
    "359:RAZOR_WIND","320:WATER_SPOUT","323:ERUPTION","381:LUSTER_PURGE",
    "380:MIST_BALL","386:PSYCHO_BOOST","351:WEATHER_BALL","385:DOOM_DESIRE",
  }
  for _,action in ipairs(actions) do
    local dex,name=action:match("(%d+):(.+)")
    local key=dex..":MOVE_"..name
    local move=assert(w.library.moves[key],key)
    kernel.sim.setSpecies(w,a,tonumber(dex))
    a.moves,a.x,a.y={key},x,y
    b.x,b.y=x+22,y
    if move.behavior.kind=="strike" then b.x=x+move.tuning.range/2 end
    a.hurt,a.knockback,b.knockback=0,nil,nil
    a.hp,a.stamina,a.cooldowns[key]=math.floor(a.maxHP*0.7),a.maxStamina,0
    b.hp,b.sleep,b.hurt,b.invulnerable=b.maxHP,30,0,0
    if name=="WEATHER_BALL" then w.weather={name="rain",remaining=5,duration=5} end
    if name=="HEAL_BELL" then a.statuses.numb={remaining=6,multiplier=0.7} end
    a.invulnerable=60
    assert(kernel.sim.attack(w,a,key,b.x,b.y),key.." was not cast")
    assert(a.stamina<a.maxStamina,key)
    for _=1,240 do
      if not a.attack and s.hitLag<=0 then break end
      U.wait(1)
    end
    U.wait(name=="DOOM_DESIRE" and 150 or 15)
    assert(not a.attack and not s.failed and not s.closed,key.." "..tostring(s.failed))
    if name=="SLACK_OFF" then assert(a.hp==a.maxHP) end
    if name=="HEAL_BELL" then assert(not a.statuses.numb) end
    if name=="TAIL_GLOW" then assert(w.mistyStats.stage(a,"spAtk")==2) end
    if name=="HOWL" then assert(w.mistyStats.stage(a,"attack")==1) end
    if move.adaptation.damage>0 then assert(b.hp<b.maxHP,key.." missed") end
    print("Cast",key,b.maxHP-b.hp)
  end
  a.species,a.moves=254,{"254:MOVE_LEAF_BLADE"}
end
