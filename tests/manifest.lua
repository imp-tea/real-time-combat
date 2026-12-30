-- Exercise the same manifest and range parsers as a stamped release build.
local engine,dir,archive=arg[1],arg[2],arg[3]
package.path=engine.."/?.lua;"..engine.."/?/init.lua;"..package.path
for i=4,#arg do assert(loadfile(dir.."/"..arg[i])) end
local file=assert(io.open(dir.."/manifest.json","r"))
local raw=assert(require("src.link.Json").decode(file:read("*a")))
file:close()
local manifest=require("src.mods.Manifest").validate(raw,dir)
local semver=require("src.mods.Semver")
-- Source checkouts skip the version gate. Exercise the release launcher in memory.
local version=require("src.core.Version")
local launcher=require("src.mods.LauncherMods")
local original=version.engine
local function checkRelease(release,accepted)
  version.engine=release
  assert(semver.satisfies(release,manifest.game_version)==accepted,release)
  for _,game in ipairs(raw.games) do
    local row=launcher.deriveList({manifest},{},game)[1]
    assert(row.status==(accepted and "ok" or "warn"),game.." "..release.." "..row.status)
  end
end
for _,release in ipairs({"0.4.20","0.4.21","0.4.22","0.4.23","0.4.24","0.4.25","0.4.26","0.4.99"}) do
  checkRelease(release,true)
end
checkRelease("0.4.19",false)
checkRelease("0.5.0",false)
version.engine=original
assert(#manifest.required_imports==1 and manifest.required_imports[1].id=="pmd")
print("PASS engine manifest and Lua syntax",#arg-3)

-- The release name differs from the installed ID. Exercise the launcher's
-- selection with the same two assets attached by the release workflow.
local release=assert(require("src.mods.ModUpdate").parseRelease({
  tag_name="v"..raw.version,
  assets={{name=archive..".sha256"},{name=archive}},
},manifest.id))
assert(release.zip and release.zip.name==archive and release.version==raw.version)
print("PASS launcher update selection",release.zip.name)

local spec=manifest.required_imports[1]
assert(spec.size==33554432 and spec.md5[1]==require("src.import.pmd.PmdImport").MD5)
local decode=dofile(dir.."/catalog_json.lua")
local encode=dofile(dir.."/import/encode.lua")
local record=decode(encode({key={-2,3.1e-4,false,true}}))
assert(record.key[1]==-2 and record.key[2]==3.1e-4 and not record.key[3] and record.key[4])
assert(not pcall(decode,'return {}'))
assert(not pcall(decode,'[] trailing data'))
assert(not pcall(encode,'a"b'))
local rules=assert(io.open(dir.."/rules.json"))
local compiled=decode(rules:read("*a"))
rules:close()
assert(compiled.templates.MOVE_TACKLE and compiled.batches.MOVE_ROCK_SLIDE)
assert(compiled.templates.MOVE_DIG.impact.move=="MOVE_DIG_2ND_TURN")
local native=dofile(dir.."/native_move.lua")
for _,name in ipairs({"LEAF_BLADE","BLAZE_KICK","MUDDY_WATER","WHIRLPOOL","PSYCHO_BOOST",
  "GRASSWHISTLE","SMELLINGSALT","WEATHER_BALL","DOOM_DESIRE","NATURE_POWER","BIDE","ASSIST","MAGIC_COAT"}) do
  local key="MOVE_"..name
  assert(compiled.templates[key].kind and compiled.batches[key].cost>0)
  assert(native({id="000:"..key})>0)
end
assert(compiled.templates.MOVE_BIDE.status_duration==2)
assert(compiled.templates.MOVE_MAGIC_COAT.status_duration==5)
assert(compiled.batches.MOVE_SPLASH.tuning.radius==10)
assert(compiled.batches.MOVE_MORNING_SUN.tuning.cleanse_radius==24)
assert(compiled.batches.MOVE_REFRESH.tuning.cleanse_radius==12)
local tricks=dofile(dir.."/trick_moves.lua")({})
assert(compiled.batches.MOVE_SILVER_WIND.tuning.revision==tricks.SILVER_WIND)
local policy=dofile(dir.."/encounter_policy.lua")
assert(policy.wildAllowed("RU_ROUTE101",252) and policy.wildAllowed("EM_ROUTE101",386))
assert(not policy.wildAllowed("FR_ROUTE_1",387))
print("PASS direct ROM contract and compiled rules")
