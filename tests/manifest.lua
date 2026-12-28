-- Exercise the same manifest and range parsers as a stamped release build.
local engine,dir=arg[1],arg[2]
package.path=engine.."/?.lua;"..engine.."/?/init.lua;"..package.path
for i=3,#arg do assert(loadfile(dir.."/"..arg[i])) end
local file=assert(io.open(dir.."/manifest.json","r"))
local raw=assert(require("src.link.Json").decode(file:read("*a")))
file:close()
local manifest=require("src.mods.Manifest").validate(raw,dir)
local semver=require("src.mods.Semver")
assert(semver.satisfies("0.4.20",manifest.game_version))
assert(not semver.satisfies("0.4.18",manifest.game_version))
assert(#manifest.required_imports==1 and manifest.required_imports[1].id=="pmd")
print("PASS engine manifest and Lua syntax",#arg-2)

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
print("PASS direct ROM contract and compiled rules")
