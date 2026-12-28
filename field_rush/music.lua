-- FireRed 0.4.20 has a single active BGM player. Keep the live battle
-- queue (including unplayed buffers) and let its own synchronous player
-- handle the short intervening scene. The engine still owns song choices,
-- mixing options, cries, fanfares and the final return to map music.
local Audio=require("src.core.game3.audio")
local Music={}
local mixing
local function mix(owner,gain)
  if not gain and mixing~=owner then return end
  mixing=gain and owner or nil
  local src=Audio._bgmSource
  if not src then return end
  -- Recompute from the engine's current cry duck and fade, never from
  -- last frame's attenuated volume. This leaves the user's setting alone.
  Audio.setBgmVolume((Audio._duck or 1)*256)
  if gain then src:setVolume(src:getVolume()*gain) end
end
Music.native=setmetatable({setBgmMixGain=mix},{__index=Audio})

local playback={"_currentSong","_worker","_cmdCh","_outCh","_bgmSource","_bgmGen",
  "_bgmLocal","_bgmEpoch","_bgmQueuedAt","_bgmBaseAt","_pendingBgm","_fadeIn","_fadeOut"}
-- Restore the real player before FireRed stops a session, even if the
-- player exits during a Pokédex entry or an evolution. Shutdown needs
-- the original thread and command channel in order to join the worker.
function Music.release(s)
  local held=s.musicHold
  if not held then return end
  s.musicHold=nil
  if Audio.endSession==held.cleanup then Audio.endSession=held.endSession end
  local temp=Audio._bgmSource
  for _,k in ipairs(playback) do Audio[k]=held[k] end
  if temp then temp:stop() end
end

function Music.hold(s)
  if s.musicHold then return s.musicHold._currentSong end
  local song,src=Audio.currentSong(),Audio._bgmSource
  -- A replacement soundtrack may have no native sequencer to park.
  if not (song and src and (Audio._bgmGen==song.id or Audio._bgmLocal)) then return song end
  local held={endSession=Audio.endSession}
  held.cleanup=function(...)
    Music.release(s)
    return held.endSession(...)
  end
  for _,k in ipairs(playback) do held[k]=Audio[k] end
  mix(s.audio,nil)
  src:pause()
  if Audio._cmdCh then Audio._cmdCh:push({cmd="pause"}) end
  s.musicHold=held
  Audio.endSession=held.cleanup
  for _,k in ipairs(playback) do Audio[k]=nil end
  -- false selects the existing fallback. nil would launch another worker
  -- on the same channels and discard the battle's queued audio.
  Audio._worker,Audio._bgmPaused=false,false
  Audio._bgmQueuedAt,Audio._bgmBaseAt={},0
  return song
end

function Music.resume(s,song)
  if not s.musicHold then
    if song then Audio.playSong(song.id) end
    return
  end
  Music.release(s)
  if Audio._suspended then
    -- Focus regain restarts the queue. Unmute its producer now.
    if Audio._cmdCh then Audio._cmdCh:push({cmd="resume"}) end
  else Audio.resumeBgm() end
  Audio.applyGain()
end
return Music
