-- Probe the geometry of individual maps with the same pair of fighters.
-- These are scripted encounters, independent of a map's wild tables.
return function(game,U,out)
  local P=require("src.core.game3.player")
  local C=require("src.core.game3.collision")
  local Map=require("src.core.game3.map")
  local Bridge=require("src.core.game3.battle_bridge")
  local Field=require("src.core.game3.field")
  assert(game.mods.exports.papermon.battle)
  local session=game.session
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  local cases={
    {"CELADON_CITY",28,14},{"LAVENDER_TOWN",16,10},{"PEWTER_CITY",25,13},
    {"VIRIDIAN_FOREST",13,31},{"PALLET_TOWN",6,17,"fish"},{"ROUTE_12",11,50,"surf"},
    {"MT_MOON_B2F",22,29},{"MT_MOON_B1F",5,16},{"MT_MOON_1F",33,20},
    {"MT_EMBER_EXTERIOR",26,34},{"ROCK_TUNNEL_1F",16,20,"dark"},
    {"ROCK_TUNNEL_1F",16,20,"lit"},{"ROCK_TUNNEL_B1F",22,13,"lit"},
    {"PLAYERS_HOUSE_1F",5,5},{"PEWTER_CITY_GYM",6,12},
    {"PALLET_TOWN",8,14},{"VIRIDIAN_CITY",18,19},{"CERULEAN_CITY",22,22},
    {"VERMILION_CITY",22,20},{"FUCHSIA_CITY",20,19},{"SAFFRON_CITY",34,41},{"CINNABAR_ISLAND",14,5},
    -- No paid visit. The separate safari case checks native capture rules.
    {"SAFARI_ZONE_CENTER",23,23},{"SAFARI_ZONE_NORTH",33,18},
    {"SAFARI_ZONE_WEST",18,22},{"SAFARI_ZONE_EAST",21,17},
    {"ROUTE_19",13,31,"surf"},
  }
  local function scene(name,x,y,mode)
    local id="FR_"..name
    local wet=mode=="surf"
    P.surfing=false
    Map.load(nil,game,id,{x=x,y=y,facing="right"})
    assert(wet and C.isWater(x,y) or not wet and C.isWalkable(x,y) and not C.isWater(x,y))
    session.x,session.y,session.facing=x,y,"right"
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.facing=x,y,"right"
    P.currentElevation,P.elevation,P.surfing=0,3,wet
    P.updateElevation(x,y)
    U.wait(35)
    if mode=="dark" or mode=="lit" then
      local view=require("src.core.game3.field_view")
      assert(view.flashRadius(),"expected a dark cave")
      if mode=="lit" then
        require("src.core.game3.field_effects").startFlash()
        U.wait(180)
        assert(not view.flashRadius(),"Flash did not clear the mask")
      end
    end
    local tag=name:lower()..(mode and "-"..mode or "")
    print("Staging",tag,x,y);io.stdout:flush()
    if mode=="fish" then assert(Field.tryFishingEncounter(0))
    else assert(Bridge.startWild(nil,game,{species=7,level=45},{terrain=wet and "surf" or nil})) end
    local s=assert(out.active,tag)
    local function shot(suffix)
      assert(U.still(game,os.getenv("RTB_OUT").."/"..tag..suffix..".png"))
      assert(not s.failed and not s.ground.layout)
      local cam=assert(s.paintCamera)
      if mode=="dark" then assert(cam.tall>=12 and require("src.core.game3.field_view").flashRadius(),tag) end
      assert(cam.paper and cam.depth,tag)
      if suffix=="" then
        for _,a in ipairs(s.world.actors) do
          local u,v,scale=s.paintCamera.project((a.x+s.ground.ox-8)/16,(a.y+s.ground.oy-8)/16)
          assert(u>0 and u<1 and v>0 and v<1 and scale>0,tag.." off screen")
          if mode=="dark" and a==s.world.actors[1] then
            assert(math.abs(u-.5)<.07 and math.abs(v-.5)<.1,"lead outside the light")
          end
        end
      end
    end
    U.wait(20)
    if mode=="fish" then assert(s.wildIntro.phase=="fishing") end
    if wet then assert(s.ground.surfing) end
    shot("-intro")
    for i=1,360 do
      if s.world.time>0 then break end
      if s.introPrompt then game:keypressed("z");U.wait(3);game:keyreleased("z");U.wait(3)
      else U.wait(2) end
    end
    U.wait(6)
    assert(s.world.time>0,tag)
    shot("")
    s.finish("run");U.wait(100)
    assert(not out.active and not s.failed and session.map==id)
    assert(P.cellX==x and P.cellY==y and (not not P.surfing)==wet,tag)
  end
  for _,row in ipairs(cases) do scene(unpack(row)) end
  print("PASS Papermon scenery",#cases)
end
