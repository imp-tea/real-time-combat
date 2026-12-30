-- Scripted engine drivers skip PlatformHooks.update. Exercise that production
-- entry point explicitly before handing control to the gameplay drivers.
return function(game)
  assert(love.filesystem.getIdentity():match("^rtb%-test%-"))
  local state=assert(game.mods.exports.field_rush.preparation)
  local hooks=require("src.core.PlatformHooks")
  for id in (os.getenv("RTB_EXPECT") or ""):gmatch("[^,]+") do
    assert(game.mods.exports[id],"Companion failed to load: "..id)
  end
  -- The driver skips the production update chain outside this setup.
  -- Let SuperVoxel finish its own blocking map build before taking input.
  local voxel=game.mods.exports.supervoxel69
  local cache=voxel and voxel.lib.full
  -- Resolve first-launch prompts in this disposable profile only. The
  -- driver uses WoobOS Modern Menus and Vivid's fallback sprite set.
  local vivid=game.mods.exports.wilds_of_hoenn
  if vivid and vivid.pmdNotice then vivid.pmdNotice:markSeen("missing") end
  local woob=game.mods.exports.woob_os
  if woob then
    local notice=woob._test.env.notice
    local pending=notice.pending()
    if pending and pending.option=="modernMenus" then notice.answer(pending,true,game) end
  end
  local start=love.timer.getTime()
  local last=-1
  while not state.ready or cache and not cache.ready do
    hooks.update(game,1/60)
    if cache then assert(not cache.error,cache.error) end
    assert(not state.error,state.error)
    local p=math.floor(10*state.fraction)
    if p~=last and not os.getenv("RTB_CASE") then
      print(state.label,p*10)
      game:draw()
      if p==3 and os.getenv("RTB_OUT") then
        love.graphics.captureScreenshot(function(img)
          local file=assert(io.open(os.getenv("RTB_OUT").."/preparation.png","wb"))
          file:write(img:encode("png"):getString())
          file:close()
        end)
        love.graphics.present()
      end
      last=p
    end
    if os.getenv("RTB_STOP") and state.fraction>=0.035 then print("PASS interrupted"); return end
    assert(love.timer.getTime()-start<400,"setup timeout")
  end
  if cache then hooks.update(game,1/60) end
  local kanto=require("src.core.game3.profile").active().family=="frlg"
  -- Each base species has a sprite and move record, plus 27 Unown
  -- layouts and three Castform weather forms. Only Kanto has the two extra Cape Brink effects.
  assert(state.rebuilt+state.reused==386*2+27+3+(kanto and 255 or 253),state.rebuilt+state.reused)
  if os.getenv("RTB_RESUME") then assert(state.reused>0 and state.rebuilt>0) end
  if os.getenv("RTB_REPAIR") then assert(state.rebuilt==2) end
  print("Prepared combat",state.rebuilt,state.reused,love.timer.getTime()-start)
  if not os.getenv("RTB_CASE") then print("PASS prepared") end
  if os.getenv("RTB_WARM") then assert(state.rebuilt==0,"unnecessary rebuild") end
end
