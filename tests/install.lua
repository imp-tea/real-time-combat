return function()
  assert(love.filesystem.getIdentity():match("^rtb%-test%-"))
  local launcher = require("src.mods.LauncherMods")
  local id = os.getenv("RTB_MOD") or "realtime_battles"
  local version = assert(os.getenv("POKEPORT_VERSION"))
  local ok, result = launcher.installZip(assert(os.getenv("RTB_ZIP")), { expectId = id, replace = true })
  assert(ok, result)
  assert(result == id)
  -- The source release also ships example mods. Isolate this test.
  assert(launcher.setAllEnabled({"example_lttp_overhaul", "mystery_dungeon_follower", "example_mew_starter"}, false, version))
  assert(launcher.setEnabled(id, true, version))
  print("PASS installed and enabled " .. id)
end
