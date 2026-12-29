-- Apply the Kanto Rush cue rules to the active game's animation pack.
local library, nativeMove = ...
local pack = assert(require("src.core.game3.battle.anim").preloadPack())
local pilot = {
  EMBER=true, FLAMETHROWER=true, HYDRO_PUMP=true, SCRATCH=true,
  THUNDER_WAVE=true,
}
local curated = {
  SWORDS_DANCE={184,184}, GROWTH={195,195}, BELLY_DRUM={178,178}, BULK_UP={207,207},
  AGILITY={128,128}, FOCUS_ENERGY={206,206}, CALM_MIND={204,204}, COSMIC_POWER={236,236},
  RECOVER={188,188}, SOFTBOILED={218,218}, MORNING_SUN={221,221}, MOONLIGHT={204,204},
  REFRESH={161,161}, REST={190,190}, WISH={199,199}, RECYCLE={217,217},
  PROTECT={200,200}, DETECT={202,202}, COUNTER={115,132}, MIRROR_COAT={201,214},
  BARRIER={201,201}, REFLECT={200,200}, LIGHT_SCREEN={204,204}, SAFEGUARD={188,188},
  HARDEN={113,113}, DEFENSE_CURL={137,137}, AMNESIA={179,179}, MEDITATE={206,206},
  SHARPEN={184,184}, RAGE={187,187}, MINIMIZE={197,197}, TELEPORT={196,196},
  LEER={185,237}, GLARE={193,131}, SCARY_FACE={182,237}, MEAN_LOOK={189,163},
  FORESIGHT={203,202}, TICKLE={122,117}, YAWN={230,118}, WHIRLWIND={125,126},
  ATTRACT={219,220}, CHARM={205,238}, LOVELY_KISS={204,230}, SWEET_KISS={188,237},
  SWAGGER={186,187}, SWEET_SCENT={229,229}, SMOKESCREEN={161,152}, FLASH={185,185},
  BLOCK={168,113}, DISABLE={202,163}, ENCORE={215,216}, IMPRISON={201,149},
  LOCK_ON={203,203}, MIND_READER={202,202}, ODOR_SLEUTH={125,125}, PSYCH_UP={193,232},
  CAMOUFLAGE={183,183}, DOUBLE_TEAM={128,128}, ENDURE={207,207}, SUBSTITUTE={217,217},
  PAIN_SPLIT={173,172}, PERISH_SONG={166,166}, CURSE={114,114}, SPLASH={160,117},
  TACKLE={136,132}, RETURN={153,127}, FRUSTRATION={164,132}, FACADE={152,186},
  ENDEAVOR={160,133}, COVET={205,129}, STOCKPILE={203,203}, SPIT_UP={145,186},
  SWALLOW={114,114}, CRABHAMMER={153,116}, CLAMP={121,149}, CONSTRICT={121,163},
  WRAP={136,163}, BIND={152,163}, MEGA_PUNCH={152,186}, MEGA_KICK={153,133},
  SLASH={121,148}, SLAM={136,124}, VITAL_THROW={155,207}, SUBMISSION={136,132},
  REVERSAL={153,128}, REVENGE={152,186}, GUILLOTINE={121,148}, STRENGTH={136,132},
  SUPER_FANG={153,124}, TAKE_DOWN={136,128}, BARRAGE={117,129}, PRESENT={189,186},
  FLAIL={155,127}, CUT={121,148}, POUND={155,127}, COMET_PUNCH={155,132},
  WIDE_SLASH={121,148}, FURY_SWIPES={153,148}, VICEGRIP={136,124}, DIZZY_PUNCH={189,128},
  FURY_ATTACK={136,129}, DOUBLESLAP={155,127}, FALSE_SWIPE={121,115}, STOMP={152,128},
  KARATE_CHOP={155,128}, LOW_KICK={136,127}, CROSS_CHOP={121,133}, DOUBLE_KICK={155,116},
  TRIPLE_KICK={155,127}, BRICK_BREAK={136,124}, FOCUS_PUNCH={152,186}, SEISMIC_TOSS={155,207},
  SKY_UPPERCUT={231,133}, ROLLING_KICK={121,127}, ROCK_SMASH={136,124}, JUMP_KICK={155,116},
  HI_JUMP_KICK={153,128}, DYNAMICPUNCH={152,186}, SUPERPOWER={133,132}, CONFUSION={189,177},
  PSYBEAM={182,193}, PSYWAVE={177,201}, PSYCHIC={196,186}, FUTURE_SIGHT={203,214},
  HYPNOSIS={179,204}, DREAM_EATER={114,192}, KINESIS={200,202}, GUST={125,126},
  WATER_GUN={117,135}, BUBBLE={117,119}, RAZOR_LEAF={153,129}, VINE_WHIP={136,148},
  THUNDERBOLT={111,112}, THUNDER={131,214},
}
local fallback = {
  NORMAL=136, FIGHTING=136, FLYING=125, FIRE=144,
  WATER=117, GRASS=153, ELECTRIC=111, ICE=130,
  BUG=122, POISON=141, GROUND=152, ROCK=124,
  PSYCHIC=182, GHOST=189, DARK=183, DRAGON=164,
  STEEL=191,
}

local function sounds(id)
  local first, attack, impact
  local function add(sound, pan)
    first = first or sound
    if pan < 0 then attack = attack or sound end
    if pan > 0 then impact = impact or sound end
  end
  local seen = {}
  local function walk(rows)
    for _, row in ipairs(rows) do
      if row.se then add(row.se, row.pan or row.from or 0)
      elseif row.task == "SoundTask_LoopSEAdjustPanning" then add(row.args[1], row.args[2])
      elseif row.task == "SoundTask_FireBlast" then add(row.args[1], -64); add(row.args[2], 63) end
      if row.callback == "BulletSeed" then add(159, 63) end
      for _, key in ipairs({"label", "label1", "label2"}) do
        local label = row[key]
        if pack.labels[label] and not seen[label] then
          seen[label] = true
          walk(pack.labels[label])
        end
      end
    end
  end
  walk(pack.moves[id] or pack.moves[tostring(id)] or {})
  return first, attack, impact
end

local profiles = {clips={}, moves={}}
local function cue(sound, loop)
  local name = (loop and "auto_loop_" or "auto_se_") .. sound
  profiles.clips[name] = loop and {id=sound, loop=true, autoLoop=true} or {id=sound, to=1.2}
  return name
end

-- Where species have distinct adaptations, the lowest recipe ID owns the sound.
local recipes = {}
for key, row in pairs(library.moves) do
  local name = key:match(":MOVE_(.+)$")
  if not recipes[name] or key < recipes[name].id then recipes[name] = row end
end
local sustain = {BUBBLEBEAM=175, AURORA_BEAM=176, MEGA_DRAIN=173}
for name, row in pairs(recipes) do
  local kind, id = row.adaptation.kind, nativeMove(row)
  local p = {kind=kind, native_move_id=id}
  profiles.moves[name] = p
  if pilot[name] then
    p.status, p.manual = "pilot", true
  else
    local first, attack, impact = sounds(id)
    local launch, hit = attack or first or fallback[row.move_type] or 136, impact or first or 13
    p.status = "provisional"
    if curated[name] then
      p.status = "curated_next_wave"
      launch, hit = unpack(curated[name])
    elseif (kind == "melee" or kind == "vines") and not attack then
      launch = nil
    end
    p.release = launch and cue(launch) or "scratch_swing"
    p.release_gain = launch and .24 or .15
    if kind ~= "self" or name == "VITAL_THROW" or name == "COUNTER" or name == "MIRROR_COAT" then
      p.impact, p.impact_gain = cue(hit), .30
    end
    if row.adaptation.channel then
      p.sustain, p.sustain_gain, p.channel = cue(sustain[name] or launch or hit, true), .18, true
    end
    if name == "SOLARBEAM" then
      p.charge, p.release, p.impact, p.charge_field = cue(206, true), cue(194), cue(194), "solarCharge"
    elseif name == "GROWL" then
      p.release, p.release_gain, p.impact = cue(190), .22, nil
    end
  end
end
return profiles
