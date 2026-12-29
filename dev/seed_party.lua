-- Make a normal, editable engine save. No save files or extracted game data
-- are part of the mod. This driver only runs when a dev slot is needed.
local U=require("tests.drivers.util")
return function(game)
  assert(love.filesystem.getIdentity()=="real-time-combat-dev")
  assert(not require("src.import.CacheFs").root())
  local profile=require("src.core.game3.profile").active()
  local version=profile.id
  local Save=require("src.core.SaveData")
  if os.getenv("RTC_FRESH")~="1" then
    for _,slot in ipairs(Save.listSlots(version)) do
      if slot.exists then print("RTC save ready",version,"existing");return end
    end
  end
  local state=assert(game.mods.exports.field_rush.preparation)
  local hooks=require("src.core.PlatformHooks")
  while not state.ready do
    hooks.update(game,1/60)
    assert(not state.error,state.error)
  end

  local kanto=profile.family=="frlg"
  local city=kanto and "FR_PEWTER_CITY" or profile.map.enginePrefix.."RUSTBORO_CITY"
  local start
  for _,door in ipairs(game.data.maps[city].warps) do
    if door.destMap==city.."_GYM" then
      start={map=city,x=door.x,y=door.y+1,facing="up"}
      break
    end
  end
  assert(start,"Missing Gym door on "..city)
  game:_handleBootAction({action="new_game",name="DEV",rivalName="BLUE",start=start})
  U.wait(120)
  local s=assert(game.session)
  local Field=require("src.core.game3.field")
  local C=require("src.core.game3.constants").active()
  local Flags=require("src.core.game3.scripting.flags")
  local store=require("src.core.game3.scripting.space").store
  local function flags(names,on)
    for name in names:gmatch("%S+") do
      Flags.setFlag(store,nil,C:require("flags","FLAG_"..name),on~=false)
    end
  end
  local function vars(values)
    for key,value in pairs(values) do
      Flags.setVar(store,nil,C:require("vars","VAR_"..key),value)
    end
  end
  flags("SYS_POKEMON_GET SYS_POKEDEX_GET SYS_B_DASH")
  -- Skip the starting errands. Leave the first badge, Gym trainers and
  -- ordinary route trainers available for testing.
  if kanto then
    flags([[VISITED_OAKS_LAB BEAT_RIVAL_IN_OAKS_LAB HIDE_RIVAL_IN_LAB HIDE_POKEDEX
      HIDE_BULBASAUR_BALL HIDE_CHARMANDER_BALL HIDE_SQUIRTLE_BALL HIDE_OAK_IN_PALLET_TOWN
      WORLD_MAP_PALLET_TOWN WORLD_MAP_VIRIDIAN_CITY WORLD_MAP_VIRIDIAN_FOREST
      WORLD_MAP_PEWTER_CITY SYS_SAW_HELP_SYSTEM_INTRO OPENED_START_MENU]])
    flags("HIDE_OAK_IN_HIS_LAB SYS_PC_STORAGE_DISABLED",false)
    vars({STARTER_MON=0,MAP_SCENE_PALLET_TOWN_OAK=1,MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB=6,
      MAP_SCENE_VIRIDIAN_CITY_MART=1,MAP_SCENE_VIRIDIAN_CITY_OLD_MAN=2})
  else
    flags([[SYS_CLOCK_SET SET_WALL_CLOCK MET_RIVAL_MOM RESCUED_BIRCH RIVAL_LEFT_FOR_ROUTE103
      DEFEATED_RIVAL_ROUTE103 ADVENTURE_STARTED RECEIVED_RUNNING_SHOES SYS_TV_HOME
      VISITED_LITTLEROOT_TOWN VISITED_OLDALE_TOWN VISITED_PETALBURG_CITY VISITED_RUSTBORO_CITY]])
    vars({STARTER_MON=1,BIRCH_LAB_STATE=5,ROUTE101_STATE=3,LITTLEROOT_INTRO_STATE=7,
      LITTLEROOT_RIVAL_STATE=4,PETALBURG_GYM_STATE=2,PETALBURG_WOODS_STATE=1})
    if version=="emerald" then
      flags([[HIDE_LITTLEROOT_TOWN_BRENDANS_HOUSE_TRUCK HIDE_LITTLEROOT_TOWN_MAYS_HOUSE_TRUCK
        HIDE_LITTLEROOT_TOWN_PLAYERS_HOUSE_VIGOROTH_1 HIDE_LITTLEROOT_TOWN_PLAYERS_HOUSE_VIGOROTH_2
        HIDE_ROUTE_101_BIRCH_STARTERS_BAG HIDE_ROUTE_101_BIRCH_ZIGZAGOON_BATTLE HIDE_ROUTE_101_ZIGZAGOON
        HIDE_ROUTE_103_RIVAL HIDE_PETALBURG_WOODS_AQUA_GRUNT HIDE_PETALBURG_WOODS_DEVON_EMPLOYEE
        RECEIVED_POKEDEX_FROM_BIRCH]])
      flags("HIDE_LITTLEROOT_TOWN_BIRCHS_LAB_BIRCH HIDE_ROUTE_101_BOY",false)
      vars({LITTLEROOT_TOWN_STATE=4,LITTLEROOT_HOUSES_STATE_BRENDAN=2,OLDALE_TOWN_STATE=1,
        OLDALE_RIVAL_STATE=2,PETALBURG_CITY_STATE=3,SCOTT_PETALBURG_ENCOUNTER=1})
    else
      flags([[HIDE_MOVING_TRUCK_BRENDAN HIDE_MOVING_TRUCK_MAY HIDE_MACHOKE_MOVER_1 HIDE_MACHOKE_MOVER_2
        HIDE_BIRCH_BATTLE_POOCHYENA HIDE_BIRCH_STARTERS_BAG HIDE_POOCHYENA_ROUTE101 HIDE_RIVAL_ROUTE103
        HIDE_DEVON_PETALBURG_WOODS HIDE_EVIL_TEAM_PETALBURG_WOODS]])
      flags("HIDE_BIRCH_IN_LAB",false)
      vars({LITTLEROOT_STATE=4,LITTLEROOT_HOUSES_STATE=2,OLDALE_STATE=1,PETALBURG_STATE=3})
    end
  end
  local heal=kanto and "HEAL_LOCATION_PEWTER_CITY" or "HEAL_LOCATION_RUSTBORO_CITY"
  assert(Field.setRespawn(C:require("heal_locations",heal)))
  local Party=require("src.core.game3.party")
  local Pokemon=require("src.core.game3.pokemon")
  local Exp=require("src.core.game3.battle.experience")
  local team=kanto and {1,4,7,25,12} or {255,258,252,280,276}
  for index,dex in ipairs(team) do
    local ok,_,mon=Party.giveMon(s,assert(Pokemon.speciesFromNational(dex)),index<=3 and 15 or 14)
    assert(ok and mon,"Could not create party member "..dex)
    Exp.syncExpToLevel(mon)
  end
  Party.healAll(s.party)
  s.money=15000
  local Bag=require("src.core.game3.bag")
  local items={POKE_BALL=20,GREAT_BALL=10,POTION=12,SUPER_POTION=6,ANTIDOTE=5,
    PARALYZE_HEAL=5,REVIVE=3,RARE_CANDY=6,OLD_ROD=1}
  if kanto then items.TOWN_MAP=1;items.TM_CASE=1 end
  for item,count in pairs(items) do
    assert(Bag.add(s.bag,C:require("items","ITEM_"..item),count),item)
  end
  U.wait(30)
  assert(s.map==city and s.x==start.x and s.y==start.y and not Field.isLocked())
  assert(require("src.core.game3.collision").isWalkable(s.x,s.y))
  assert(game:saveOffered() and not Flags.getFlag(store,nil,C:require("flags","FLAG_BADGE01_GET")))
  local slot=assert(Save.createSlot(version))
  assert(Save.setActiveSlot(version,slot))
  assert(Save.activeSlot(version)==slot and not love.filesystem.getInfo(Save.saveFilename(version)))
  -- Skip the artificial "arrived in Pewter" recap on the first Continue.
  if kanto then s.questLog=nil end
  assert(game:saveGame(),"Failed to save "..version)
  local label=slot=="slot1" and "Dev" or "Dev "..slot:match("%d+$")
  assert(Save.renameSlot(version,slot,label.." - Before "..(kanto and "Brock" or "Roxanne")))
  local saved=assert(Save.load(version))
  assert(saved.map==city and #saved.party==5 and saved.money==15000)
  print("RTC save ready",version,slot,saved.map,saved.x,saved.y)
end
