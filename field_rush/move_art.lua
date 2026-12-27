-- One set of move renderers shared by simulation feedback and field drawing.
local module,kernel,library,Emitters,Vines,GroundTerrain,Ground=...
local art={Ground=Ground}
art.SteelMoves = module("steel_moves",kernel,library.moves)
art.DragonMoves = module("dragon_moves",kernel,library.moves,Emitters)
art.Needles = module("needle_art")
art.StrikeArt = module("strike_art")
art.MoveArt = {
  order={"BUG","GHOST","POISON","ICE","GROUND","ROCK","GRASS","DARK","FLYING","NORMAL","FIGHTING","PSYCHIC","WATER"},
  WATER=module("water_strikes",kernel,library.moves,art.StrikeArt),
  PSYCHIC=module("psychic_moves",kernel,library.moves,Emitters),
  FIGHTING=module("fighting_moves",kernel,library.moves,module("heavy_fighting",kernel),
    module("grapple_moves",kernel,art.StrikeArt)),
  NORMAL=module("normal_moves",kernel,library.moves,Emitters,module("sound_moves",kernel,Emitters),
    module("combo_moves",kernel,Emitters),module("power_moves",kernel,Emitters),
    module("strike_moves",kernel,Emitters,art.Needles),module("wild_moves",kernel,Emitters,art.StrikeArt),
    module("charged_strikes",art.StrikeArt),
    module("grip_moves",kernel,art.StrikeArt,GroundTerrain),module("blast_moves",kernel,art.StrikeArt),
    module("reserve_moves",art.StrikeArt,Emitters,kernel.sim),art.StrikeArt),
  GRASS=module("grass_moves",kernel,library.moves,Emitters,Vines),
  DARK=module("dark_moves",kernel,library.moves,Emitters),
  FLYING=module("flying_moves",kernel,library.moves,Emitters),
  ICE=module("ice_moves",kernel,library.moves,Emitters),
  GROUND=module("ground_moves",kernel,library.moves,Emitters,art.Ground),
  ROCK=module("rock_moves",kernel,library.moves,Emitters,module("cover_art")),
  BUG=module("bug_moves",kernel,library.moves,Emitters,art.Needles),
  GHOST=module("ghost_moves",kernel,library.moves,Emitters),
  POISON=module("poison_moves",kernel,library.moves,Emitters)
}
return art
