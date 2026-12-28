-- Simulate audio device/session changes that are hard to exercise in a
-- running driver. The FireRed tests cover real sources, queues and scenes.
local dir=assert(arg[1],"Expected a Real Time Combat mod directory").."/"
local source={volume=.8}
function source:setVolume(value) self.volume=value end
function source:getVolume()return self.volume end
function source:pause()self.paused=true end
local song,worker,buffers={id=9},{},{{at=61234}}
local commands={}
local channel={}
function channel.push(_,msg)commands[#commands+1]=msg.cmd end
local audio={_currentSong=song,_worker=worker,_cmdCh=channel,_outCh={},_bgmSource=source,
  _bgmGen=song.id,_bgmVolume=.8,_duck=.5,_bgmQueuedAt=buffers,_bgmEpoch=16}
function audio.currentSong()return audio._currentSong end
function audio.setBgmVolume(n)
  audio._duck=n/256
  audio._bgmSource:setVolume(audio._bgmVolume*audio._duck)
end
function audio.applyGain()audio.setBgmVolume(audio._duck*256) end
function audio.resumeBgm()source.paused=false;channel:push({cmd="resume"}) end
function audio.playSong(id)audio.restarted=id end
local function released()
  assert(audio._bgmSource==source and audio._worker==worker and audio._cmdCh==channel)
  assert(audio._currentSong==song and audio._bgmQueuedAt==buffers and audio._bgmEpoch==16)
  assert(not audio._bgmLocal and audio._bgmGen==9 and not audio.restarted)
end
function audio.endSession()released();return "closed" end
local ending=audio.endSession
package.loaded["src.core.game3.audio"]=audio
local music=dofile(dir.."music.lua")
local battle={audio={}}
local mix=music.native.setBgmMixGain
for _=1,5 do mix(battle.audio,.45) end
assert(math.abs(source.volume-.18)<.0001)
mix({},nil)
assert(math.abs(source.volume-.18)<.0001)
local function interrupt()
  local temp={}
  function temp:stop()self.stopped=true end
  assert(music.hold(battle)==song and music.hold(battle)==song)
  assert(source.paused and commands[#commands]=="pause" and source.volume==audio._bgmVolume*audio._duck)
  assert(audio._worker==false and not audio._cmdCh and not audio._bgmSource)
  audio._bgmSource,audio._bgmLocal,audio._currentSong=temp,{},{id=10}
  return temp
end
local interlude=interrupt()
audio._bgmVolume=.6
music.resume(battle,song)
released()
assert(audio.endSession==ending and interlude.stopped and not source.paused)
assert(source.volume==.3 and audio._duck==.5 and audio._bgmVolume==.6)
interlude=interrupt()
audio._suspended=true
music.resume(battle,song)
released()
assert(source.paused and interlude.stopped and commands[#commands]=="resume")
audio._suspended=false
interlude=interrupt()
assert(audio.endSession()=="closed" and audio.endSession==ending)
assert(interlude.stopped and not battle.musicHold)
audio._bgmGen=nil
assert(music.hold(battle)==song and not battle.musicHold)
music.resume(battle,song)
assert(audio.restarted==song.id)
print("PASS music volume, held queue, focus, shutdown and fallback")
