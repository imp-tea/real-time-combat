-- Render the original Kanto Rush cue bank from the imported FireRed sounds.
-- Stock v0.4.18 lacks the conversion's per-owner music ducking API. Leave
-- the native music mix intact and close only the voices owned by this mod.
local module,K=...
local bank=module("combat_sound_bank")
local profiles=module("combat_audio_profiles")
bank.configure(profiles.clips)
local Audio=module("combat_audio")(bank,module("combat_sound_pool"),K,profiles,module("combat_audio_auto"))
function Audio.updateMusic() end
function Audio:close()
  if self.closed then return end
  self.closed=true
  self.pool:close()
  self.states={}
end
return {new=Audio.new,capture=module("capture")(bank)}
