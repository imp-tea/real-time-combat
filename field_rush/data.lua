-- Preparation runs in short steps before the title screen accepts input.
-- The PMD decoder uses engine APIs which are unavailable in pure worker jobs.
local mod,load=...
local Data={portraitPixels=load("portrait_pixels.lua")}
local state={label="Reading game data",fraction=0}
mod.exports.preparation=state
local decode=load("catalog_json.lua")
local cache=load("import/cache.lua",mod,decode,load("import/encode.lua"))
Data.revision=cache.revision
local library
local phases={
  ["Preparing fighters"]={0,0.66},
  ["Fitting attacks"]={0.66,0.22},
  ["Preparing effects"]={0.88,0.12}
}
local function progress(label,done,total)
  local phase=phases[label]
  state.label=label
  state.fraction=phase[1]+phase[2]*done/total
  coroutine.yield()
end
local function build(prepareCombat)
  cache.rebuilt,cache.reused=0,0
  local rules=decode(assert(mod:read("rules.json")))
  local db=load("import/rom.lua",mod,rules)
  local lib=rules.base
  lib.dojo,lib.tacticalFieldTrial,lib.tacticalAI=false,false,true
  lib.moveCategories,lib.evolutionParents=db.categories,db.parents
  lib.bodies,lib.effects,lib.unownLayouts,lib.scales,lib.rescueScales={},{},{},{},{}
  lib.moves,lib.fieldMoves,lib.defaultFieldMoves,lib.learnsetHistory,lib.moveCosts={},{},{},{},{}
  local sprites=load("import/bodies.lua",db,rules,load("import/shiny.lua",rules,Data.portraitPixels),cache)
  sprites(lib,progress)
  local fit=load("import/fitting.lua",rules,lib,cache)
  local moves=load("import/compile_moves.lua",db,rules,cache,fit,load("import/recipes.lua",db,rules))
  local effects=moves(lib,progress)
  load("import/effects.lua",db,cache,load("import/variants.lua"))(lib,effects,progress)
  cache.finish()
  Data.drawItemIcon=load("item_icon.lua",mod,load)
  library=lib
  state.label="Loading combat code"
  prepareCombat()
  state.rebuilt,state.reused=cache.rebuilt,cache.reused
  state.ready=true
end
local task=coroutine.create(build)
function Data.step(prepareCombat)
  if state.error then return end
  local stop=love.timer.getTime()+0.012
  repeat
    local ok,err=coroutine.resume(task,prepareCombat)
    if not ok then
      state.error=tostring(err)
      mod.log:error("Combat setup failed: %s",state.error)
      return
    end
  until state.ready or love.timer.getTime()>=stop
  if state.ready then task=nil end
end
function Data.event(e)
  if state.ready then return false end
  if state.error and e.phase=="pressed" and (e.key=="r" or e.button=="a") then
    task=coroutine.create(build)
    state.error,state.label,state.fraction=nil,"Checking saved progress",0
  end
  return true
end
function Data.draw(v)
  local g=love.graphics
  local w,h=v.width,v.height
  g.push("all")
  g.origin()
  g.setColor(0.04,0.07,0.12,1)
  g.rectangle("fill",0,0,w,h)
  local scale=math.min(w/400,h/240)
  g.translate(w/2,h/2)
  g.scale(scale)
  g.setColor(0.38,0.88,0.8,1)
  g.printf("REAL TIME COMBAT", -180,-70,360,"center")
  g.setColor(1,1,1,1)
  if state.error then
    g.printf("Combat setup paused", -180,-40,360,"center")
    g.printf(state.error:sub(1,130),-180,-18,360,"center")
    g.printf("Check free space and game imports. Press R to retry.",-180,52,360,"center")
  else
    local title=cache.previous and "Loading combat assets" or "Preparing combat assets"
    g.printf(title,-180,-36,360,"center")
    g.setColor(0.14,0.21,0.29,1)
    g.rectangle("fill",-136,-6,272,7,3,3)
    g.setColor(0.38,0.88,0.8,1)
    g.rectangle("fill",-136,-6,272*state.fraction,7,3,3)
    g.setColor(0.85,0.9,0.96,1)
    g.printf(state.label.."   "..math.floor(100*state.fraction).."%",-180,14,360,"center")
    if not cache.previous then g.printf("Progress is saved on this device.",-180,52,360,"center") end
  end
  g.pop()
end
function Data:read(name) return cache.read(name) end
function Data:image(path)
  return love.graphics.newImage(love.filesystem.newFileData(self:read(path),path))
end
function Data.library() return assert(library,"Combat assets are still loading") end
return Data
