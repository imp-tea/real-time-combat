-- Render the original Kanto Rush cue bank from the imported FireRed sounds.
local module,K,lib,native=...
local music=module("music")
local bank=module("combat_sound_bank")
local profiles=module("combat_audio_profiles",lib,native)
bank.configure(profiles.clips)
local Audio=module("combat_audio",music.native)(bank,module("combat_sound_pool"),K,profiles,module("combat_audio_auto"))
return {new=Audio.new,capture=module("capture",music)(bank),music=music}
