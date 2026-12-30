return function()
  assert(love.filesystem.getIdentity():match("^rtb%-test%-"))
  local launcher = require("src.mods.LauncherMods")
  local id = os.getenv("RTB_MOD") or "field_rush"
  local version = assert(os.getenv("POKEPORT_VERSION"))
  local previous = os.getenv("RTB_PREVIOUS")
  if previous then
    -- Check replacement without re-enabling mods or importing PMD again.
    local function check(expected)
      local rows = {}
      for _,row in ipairs(launcher.list(version)) do rows[row.id] = row end
      local rtc = assert(rows[id])
      assert(rtc.enabled and rtc.manifest.version == expected, expected)
      assert(rtc.status == "ok" and rtc.missingRequiredImports == 0, rtc.status)
      for name in (os.getenv("RTB_EXPECT") or ""):gmatch("[^,]+") do
        assert(rows[name] and rows[name].enabled, name)
      end
    end
    check(previous)
    assert(launcher.installZip(assert(os.getenv("RTB_ZIP")), {expectId=id, replace=true}))
    check(assert(os.getenv("RTB_TARGET")))
    print("PASS replaced", previous, os.getenv("RTB_TARGET"))
    return
  end
  local companions=os.getenv("RTB_COMPANIONS")
  if companions then
    local packages=require("src.link.Json").decode(companions)
    for name,path in pairs(packages) do
      assert(launcher.installZip(path,{expectId=name}))
    end
    for name in pairs(packages) do assert(launcher.setEnabled(name,true,version)) end
    print("PASS installed companions")
    return
  end
  local ok, result = launcher.installZip(assert(os.getenv("RTB_ZIP")), { expectId = id, replace = true })
  assert(ok, result)
  assert(result == id)
  -- The source release also ships example mods. Isolate this test.
  assert(launcher.setAllEnabled({"example_lttp_overhaul", "mystery_dungeon_follower", "example_mew_starter"}, false, version))
  if os.getenv("RTB_WITH_MEW") then assert(launcher.setEnabled("example_mew_starter",true,version)) end
  assert(launcher.setEnabled(id, true, version))
  local function installed()
    for _,row in ipairs(launcher.list(version)) do
      if row.id==id then return row end
    end
    error("Missing mod in launcher")
  end
  local row=installed()
  assert(row.missingRequiredImports==1 and row.status=="needs_import",row.status)
  local file=assert(io.open(assert(os.getenv("RTB_DATA")),"rb"))
  local bytes=file:read("*a")
  file:close()
  local imports=require("src.mods.RequiredImports")
  if os.getenv("RTB_LEGACY") then
    assert(row.manifest.version=="0.9.0")
    assert(imports.importData(row.manifest,"combat",bytes))
    assert(installed().status=="ok")
    print("PASS installed legacy reference")
    return
  end
  local wrong=bytes:sub(1,-2)..string.char((bytes:byte(-1)+1)%256)
  assert(not imports.importData(row.manifest,"pmd",wrong))
  assert(installed().status=="needs_import")
  assert(imports.importData(row.manifest,"pmd",bytes))
  -- An update must preserve the player's separately imported data.
  assert(launcher.installZip(os.getenv("RTB_ZIP"), {expectId=id, replace=true}))
  row=installed()
  assert(row.status=="ok" and row.enabled and row.missingRequiredImports==0,row.status)
  print("PASS installed and enabled " .. id)
end
