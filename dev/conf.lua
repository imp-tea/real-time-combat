-- Install through the engine's launcher API without opening a second window.
function love.conf(t)
  t.identity="real-time-combat-dev"
  t.window=false
  t.modules.audio=false
  t.modules.sound=false
  t.modules.joystick=false
end
