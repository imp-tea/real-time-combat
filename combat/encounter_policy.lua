-- Match battle participants to their overworld objects for staging.
-- Scripted rivals are coordinate events,
-- so their object identity cannot be inferred through trainer sight data.
local E={}
-- Gym leaders and Giovanni stay at their posts. League opponents stage
-- in the open part of their room, and story rivals retreat alongside Red.
E.stationaryBossClasses={[83]=true,[84]=true}
function E.holdsPosition(trainerClass)return E.stationaryBossClasses[tonumber(trainerClass)]==true end
E.trainers={
 FR_OAKS_LAB={[326]=8,[327]=8,[328]=8},
 FR_ROUTE_22={[329]=1,[330]=1,[331]=1},
 FR_VIRIDIAN_FOREST={[102]=3,[103]=4,[104]=5,[531]=9,[532]=10},
 FR_PEWTER_CITY_GYM={[142]=2,[414]=1},
}

E.trainers.FR_ROUTE_3={[89]=9,[90]=6,[105]=8,[106]=5,[107]=3,[116]=7,[117]=4,[118]=2}
E.trainers.FR_MT_MOON_1F={[91]=6,[108]=5,[109]=2,[120]=4,[121]=1,[169]=3,[181]=7}
E.trainers.FR_MT_MOON_B2F={[170]=3,[351]=5,[352]=7,[353]=6,[354]=4}
E.trainers.FR_CERULEAN_CITY={[332]=8,[333]=8,[334]=8,[355]=2}
E.trainers.FR_ROUTE_24={[92]=4,[110]=6,[122]=3,[123]=5,[143]=7,[144]=2,[356]=1}
E.trainers.FR_ROUTE_25={[93]=2,[94]=4,[95]=8,[125]=9,[153]=5,[182]=1,[183]=6,[184]=3,[471]=7}
E.trainers.FR_CERULEAN_CITY_GYM={[150]=2,[234]=1,[415]=3}

-- S.S. Anne rival variants 426–428 share Blue (local object 1).
E.trainers.FR_ROUTE_11={[97]=1,[98]=3,[99]=8,[100]=4,[221]=7,[222]=10,[258]=2,[259]=5,[260]=9,[261]=6}
E.trainers.FR_ROUTE_6={[111]=1,[112]=4,[145]=2,[146]=6,[151]=3,[152]=5}
E.trainers.FR_SSANNE_1F_ROOM2={[96]=2,[126]=1}
E.trainers.FR_SSANNE_1F_ROOM5={[422]=1}
E.trainers.FR_SSANNE_1F_ROOM7={[421]=1}
E.trainers.FR_SSANNE_2F_CORRIDOR={[426]=1,[427]=1,[428]=1}
E.trainers.FR_SSANNE_2F_ROOM2={[223]=1,[482]=2}
E.trainers.FR_SSANNE_2F_ROOM4={[127]=2,[483]=1}
E.trainers.FR_SSANNE_B1F_ROOM1={[140]=2,[224]=1}
E.trainers.FR_SSANNE_B1F_ROOM2={[138]=1}
E.trainers.FR_SSANNE_B1F_ROOM3={[139]=1}
E.trainers.FR_SSANNE_B1F_ROOM4={[136]=2,[137]=1}
E.trainers.FR_SSANNE_DECK={[134]=4,[135]=1}
E.trainers.FR_VERMILION_CITY_GYM={[141]=3,[220]=2,[416]=1,[423]=5}

-- A shared native trainer record, with a distinct overworld owner for each roster slot.
E.pairs={
  FR_ROUTE_8={[484]={12,13}},  -- Clefairy, Jigglypuff
  FR_ROUTE_16={[489]={9,8}},   -- Jed's Rapidash, Lea's Ninetales
}
-- Road through Rock Tunnel to the Rainbow Badge.
E.trainers.FR_ROUTE_9={[114]=5,[115]=6,[148]=4,[149]=9,[154]=1,[155]=8,[185]=3,[186]=7,[465]=2}
E.trainers.FR_ROUTE_10={[156]=6,[157]=1,[162]=5,[163]=3,[187]=2,[188]=4}
E.trainers.FR_ROCK_TUNNEL_1F={[168]=7,[192]=6,[193]=5,[194]=4,[474]=1,[475]=2,[476]=3}
E.trainers.FR_ROCK_TUNNEL_B1F={[158]=3,[159]=7,[164]=1,[165]=6,[166]=8,[189]=2,[190]=4,[191]=5}
E.trainers.FR_ROUTE_8={[128]=4,[129]=6,[130]=7,[131]=1,[171]=9,[172]=3,[173]=5,[262]=8,[264]=2,[535]=14,[536]=15}
E.trainers.FR_CELADON_CITY_GYM={[132]=1,[133]=6,[160]=3,[265]=2,[266]=4,[267]=5,[402]=8,[417]=7}

-- Silph Scope quest. Object IDs refer to the native scripts on each floor.
E.trainers.FR_CELADON_CITY_GAME_CORNER={[357]=11}
E.trainers.FR_ROCKET_HIDEOUT_B1F={[358]=2,[359]=1,[360]=4,[361]=3,[362]=5}
E.trainers.FR_ROCKET_HIDEOUT_B2F={[363]=1}
E.trainers.FR_ROCKET_HIDEOUT_B3F={[364]=2,[365]=1}
E.trainers.FR_ROCKET_HIDEOUT_B4F={[348]=1,[366]=6,[367]=5,[368]=3}
E.trainers.FR_POKEMON_TOWER_2F={[429]=1,[430]=1,[431]=1}
E.trainers.FR_POKEMON_TOWER_3F={[441]=1,[442]=2,[443]=3}
E.trainers.FR_POKEMON_TOWER_4F={[444]=3,[445]=1,[446]=2}
E.trainers.FR_POKEMON_TOWER_5F={[447]=2,[448]=1,[449]=3,[450]=4}
E.trainers.FR_POKEMON_TOWER_6F={[451]=1,[452]=3,[453]=2}
E.trainers.FR_POKEMON_TOWER_7F={[369]=2,[370]=3,[371]=4}
-- Coordinate and map scripts can start a fight without a current talking NPC.
E.trainers.FR_ROUTE_22[435],E.trainers.FR_ROUTE_22[436],E.trainers.FR_ROUTE_22[437]=1,1,1
E.trainers.FR_SILPH_CO_7F={[432]=1,[433]=1,[434]=1}
E.trainers.FR_SILPH_CO_11F={[349]=3}
E.trainers.FR_POKEMON_LEAGUE_CHAMPIONS_ROOM={[438]=1,[439]=1,[440]=1,[739]=1,[740]=1,[741]=1}
E.trainers.FR_THREE_ISLAND={[527]=5,[528]=7,[529]=4,[742]=3}
E.trainers.FR_FOUR_ISLAND_ICEFALL_CAVE_BACK={[539]=2}
E.trainers.FR_FIVE_ISLAND_LOST_CAVE_ROOM10={[606]=1}

-- Only hide an overworld object that represents the actual wild opponent.
-- The Power Plant terminal and Lostelle remain visible during their battles.
local stationary={
  FR_CERULEAN_CAVE_B1F={[150]={3}}, FR_MT_EMBER_SUMMIT={[146]={1}},
  FR_SEAFOAM_ISLANDS_B4F={[144]={3}}, FR_POWER_PLANT={[145]={6},[101]={7,8}},
  FR_ROUTE_12={[143]={5}}, FR_ROUTE_16={[143]={10}},
  FR_POKEMON_MANSION_B1F={[151]={}}, -- local ID assigned when Mew appears
  FR_NAVEL_ROCK_BASE={[249]={1}}, FR_NAVEL_ROCK_SUMMIT={[250]={1}},
  FR_THREE_ISLAND_BERRY_FOREST={[251]={}},
}
function E.wildObject(map,dex,objects,x,y)
  local ids=stationary[map] and stationary[map][dex]
  local best,distance
  for _,id in ipairs(ids or {}) do
    local npc=objects.find(id)
    if npc and npc.visible and not npc.hidden then
      local d=(npc.cellX-x)^2+(npc.cellY-y)^2
      if d<=36 and (not distance or d<distance) then best,distance=npc,d end
    end
  end
  return best
end
function E.objectId(map,trainer,talking,objects,sight)
  local fixed=E.trainers[map] and E.trainers[map][trainer]
  if fixed or trainer==0 then return fixed or talking end
  if talking and talking>0 and sight.getTrainerId(objects.find(talking))==trainer then return talking end
  -- A quiz machine or floor script can start an NPC's battle with no speaker.
  for _,id in ipairs(objects.listActive()) do
    local npc=objects.find(id)
    if npc and npc.visible~=false and not npc.hidden and sight.getTrainerId(npc)==trainer then return id end
  end
  return talking
end
function E.pairOwners(map,tid,objects,sight)
  local fixed=E.pairs[map] and E.pairs[map][tid]
  if fixed then return fixed end
  local owners={}
  for _,id in ipairs(objects.listActive()) do
    if sight.getTrainerId(objects.find(id))==tid then owners[#owners+1]=id end
  end
  if #owners==2 then table.sort(owners);return owners end
end
function E.wildAllowed(map,dex,session)
  return type(map)=="string" and dex and dex>=1 and dex<=386
end
return E
