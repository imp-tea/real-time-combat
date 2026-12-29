-- This small LÖVE process runs before the game loads the mod. That also
-- allows the next good build to replace a broken one without booting it.
local function install()
  assert(love.filesystem.getIdentity()=="real-time-combat-dev")
  package.path=assert(os.getenv("RTC_ENGINE")).."/?.lua;"..package.path
  local Launcher=require("src.mods.LauncherMods")
  local Imports=require("src.mods.RequiredImports")
  local Cache=require("src.import.CacheFs")
  assert(not Cache.root(),"Turn off portable mode before running the dev launcher")
  local Save=require("src.core.SaveData")
  if Save.loadOptions().splashVideo==nil then
    assert(Save.saveOptions({splashVideo=false}))
  end
  local ok,id=Launcher.installZip(assert(os.getenv("RTC_PACKAGE")),{replace=true,expectId="field_rush"})
  assert(ok,id)
  local function installed(game)
    for _,row in ipairs(Launcher.list(game)) do
      if row.id==id then return row end
    end
    error("RTC missing from "..game.." launcher")
  end
  local row=installed("firered")
  local manifest=row.manifest
  if row.missingRequiredImports>0 then
    local file=assert(io.open(assert(os.getenv("RTC_PMD"),"Red Rescue Team ROM required"),"rb"))
    local bytes=file:read("*a")
    file:close()
    assert(Imports.importData(manifest,"pmd",bytes))
  end
  for _,game in ipairs(manifest.games) do
    if not love.filesystem.getInfo("saves/"..game) then
      assert(Launcher.setAllEnabled({"example_lttp_overhaul","mystery_dungeon_follower","example_mew_starter"},false,game))
    end
    local entry=installed(game)
    if not entry.enabled then
      assert(Launcher.setEnabled(id,true,game))
      entry=installed(game)
    end
    assert(entry.enabled and entry.status=="ok",game..": "..tostring(entry.statusDetail or entry.status))
  end
  print("Installed Real Time Combat "..manifest.version.." for "..table.concat(manifest.games,", "))
end

function love.run()
  local ok,err=xpcall(install,debug.traceback)
  if not ok then print(err) end
  return function() return ok and 0 or 1 end
end
