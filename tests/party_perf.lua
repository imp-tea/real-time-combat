-- Run before opening Known Moves or entering combat in this process.
-- The party action list needs RTC's field move lookup on its first frame.
return function(game,U,out)
  local menu=require("src.ui.game3.party_menu")
  local session=game.session
  local now=love.timer.getTime
  local speed=game.driverSpeed
  game.driverSpeed=1
  U.wait(3)
  for n=1,2 do
    local start=now()
    menu.show(session.party,nil,{session=session})
    U.wait(1)
    local opened=(now()-start)*1000
    U.wait(34)
    assert(menu.isOpen() and menu.mode=="list")
    start=now()
    U.tap(game,"a")
    local action=(now()-start)*1000
    assert(menu.mode=="action" and not out.active)
    print("PARTY_MS",n,("open %.2f select %.2f"):format(opened,action))
    menu.close()
    U.wait(42)
    assert(not menu.isOpen())
  end
  game.driverSpeed=speed
  print("PASS party_perf")
end
