"""Build Real Time Combat for FireRed from a read-only Kanto Rush library."""
from pathlib import Path
import argparse
import json
import os
import re
import subprocess
import zipfile

REVISION = 'ef5998e416fdba9b3c2dd0e881c074df22596ca7'
ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / 'build/real-time-combat.zip'
# Use frozen local inputs when available so changes to a development
# installation cannot silently alter this project's combat library.
DEFAULT_ASSETS = ROOT / '.local/inputs/mods/kanto_field'
if not DEFAULT_ASSETS.exists():
    DEFAULT_ASSETS = Path.home() / 'Library/Application Support/LOVE/kanto-rush-dev/mods/kanto_field'
MODULES = """field_formula unown_key bindings controls_menu input_icons item_hold combat_feed summary_ui move_details field_dialogue
steel_moves dragon_moves needle_art strike_art water_strikes psychic_moves
fighting_moves heavy_fighting grapple_moves normal_moves sound_moves combo_moves
power_moves strike_moves wild_moves charged_strikes grip_moves blast_moves
reserve_moves grass_moves dark_moves flying_moves ice_moves ground_moves
rock_moves cover_art bug_moves ghost_moves poison_moves
stamina balance damage conditions loadout native_move misty_stats misty_palettes
machines ability_capsule move_summaries summary_moves type_passives fire_flying_passives grass_poison_passives ground_rock_passives ice_psychic_passives
bug_ghost_passives dragon_dark_passives steel_passives surfaces clashes status_timing
emitters flames flame_sources water_moves channel move_revision early_moves shot_moves setup_moves tactics_moves zone_moves trick_moves finisher_moves moon_moves
encounters shiny_appearance ground ground_terrain ground_zones battle_region water ledges rock_terrain
vines electric electric_moves momentum_moves complex_moves erika_moves celadon_moves
vermilion_moves scope_moves surge_finale battle_flow roster_moves held_items
items battle_exit transfer impact battle_clock view cinematic aim_indicator attack_indicator sprite_fitting
hud_style combat_controls portrait_hud status_hud hud_visibility combat_meters confusion_view
safari_habitat safari_wildlife safari_overworld safari_overworld_view
rival_tutorial tutorial_highlight safari_field safari_view safari_pilot tower_ghost vfx vfx_feedback
ai_model ai_effects ai_actions ai_fields ai_control ai_zones ai_copying ai_survival ai_conditions
ai_strikes ai_mobility ai_areas ai_reactive ai_team ai_groups ai_passives ai_trial tactical_ai
ai_behavior ai_prediction wild_ai wild_groups rocket_reinforcements leaders gym_movesets late_boss_parties ai_team_runtime ai_items ai_items_runtime
combat_sound_bank combat_audio_profiles combat_audio combat_sound_pool combat_audio_auto capture""".split()


def check_engine(engine):
    def git(*args):
        return subprocess.check_output(["git", "-C", engine, *args], text=True).strip()

    if git("rev-parse", "HEAD") != REVISION or git("status", "--porcelain"):
        raise RuntimeError("Expected the clean v0.4.18 engine")


def module_source(assets, name):
    if name == "field_formula":
        # Local pure calculator from the same build as the move data. Reuse
        # the stock ROM tables, while keeping move categories private.
        path = assets.parents[1] / "kanto-engine/src/core/game3/battle/damage.lua"
        source = path.read_text()
    else:
        source = (assets / (name + '.lua')).read_text()

    def replace(old, new, count=1):
        nonlocal source
        if source.count(old) != count:
            raise ValueError(f"Unrecognized {name} source near {old!r}")
        source = source.replace(old, new)

    if name == 'field_formula':
        replace('package.loaded["src.core.game3.battle.engine"]', 'require("src.core.game3.battle.engine")')
        replace('local Moves = require("src.core.game3.battle.moves")', """local categories=...
local Moves=setmetatable({}, {__index=require("src.core.game3.battle.moves")})
function Moves.isPhysical(move,kind)
  local category=categories[move.numId or tonumber(move.id)]
  if category then return category=="physical" end
  return Types.isPhysical(kind or move.type)
end""")
    if name == 'damage':
        replace('local Damage=require("src.core.game3.battle.damage")', '')
        replace('local nativeMove,MistyStats,B,Held=...', 'local nativeMove,MistyStats,B,Held,Damage=...')
    if name in ('rival_tutorial', 'tower_ghost'):
        replace('s.game.session.modData', 's.game.session.modData.field_rush', 2 if name == 'rival_tutorial' else 3)
    if name == 'cinematic':
        # Our resume callback can start a second KO or exit the modal.
        # Run it after the incoming pan, once the current cut has closed.
        replace('if c.resume then c.resume();c.resume=nil end', '')
        replace('if foe.hp>0 and not foe.withdrawn then return true end',
                'if foe.team==2 and foe.hp>0 and not foe.withdrawn then return true end')
        # The stock growth window advances through input, not advance().
        replace("StatGrowth.advance()", "StatGrowth.handleInput({wasPressed=function(_,key)return key=='a' end})")
        # Recall, reserve announcements and dialogue follow the actual
        # trainer for this slot, even when the other NPC started the battle.
        replace('local c,rival=s.cut,s.ground.rival', 'local c,rival=s.cut,s.cut.owner or s.ground.rival')
        replace('s.focusY,s.ground.rival)', 's.focusY,c.owner or s.ground.rival)')
        replace('or stage.rival or c.actor', 'or c.owner or stage.rival or c.actor')
        replace('return s.trainerName.." sends out "', 'return (c.trainerName or s.trainerName).." sends out "')
    if name == 'view':
        replace('or (native.eventObject==s.ground.rival.npc and s.ground.rival)',
                'or (native.eventObject==s.ground.rival.npc and s.ground.rival)\n'
                '          or (s.ground.partner and native.eventObject==s.ground.partner.npc and s.ground.partner)')
        replace('elseif body==s.ground.rival then', 'elseif body~=s.ground.trainer then')
    if name == 'bindings':
        # Use the battle and menu mappings, without installing the conversion's
        # global input handlers, menu overrides or joystick callbacks.
        source = source[:source.index('-- Recognized pads')] + 'B.pages={B.pages[1],B.pages[2],B.pages[3]}\nreturn B\n'
        replace('local game\n', 'local game,settingsFor=...\n')
        replace('game.options[settings(r)]', 'settingsFor(game.session)[settings(r)]')
        replace('game.options[name]', 'settingsFor(game.session)[name]', 2)
        start = source.index('local function save()')
        end = source.index('-- Return a proposed change')
        source = source[:start] + """local save=B.resetInput
function B.reset()
  settingsFor(game.session).kantoControls=nil
  save()
end
""" + source[end:]
    if name == 'controls_menu':
        # Embed the three combat tabs in Known Moves. Field and stock
        # menu mappings remain under the host's control.
        start = source.index('local id="kanto_controls"')
        end = source.index('local function page()')
        source = source[:start] + 'local function opened()return M.active end\n' + source[end:]
        replace('Stack.push(id,M,{fullscreen=true})', 'M.active=true')
        replace('Stack.pop(id)', 'M.active=nil')
        replace('B.install(mod,M)', '')
        replace('Hold B, Esc or click to cancel', 'Hold B or Esc to cancel')
        replace('icons.get("return",true)', 'icons.action("a",true,true,"menu")', 2)
    if name == 'hud_visibility':
        replace('local sx,sy=Renderer.wipeSx,Renderer.wipeSy', """local world=self.s.projected
 local sx,sy=Renderer.wipeSx,Renderer.wipeSy
 if world then
  for _,b in ipairs(self.bodyBoxes)do self.screenBodies[#self.screenBodies+1]={
   x=(world.x+b.x*world.scale)/scale,y=(world.y+b.y*world.scale)/scale,w=b.w*world.scale/scale,h=b.h*world.scale/scale}end
  sx,sy=nil,nil
 end""")
    if name == 'field_dialogue':
        # Keep the retirement scripts and their text together. Exclude the
        # conversion's randomized teams, specialty dialogue and quest changes.
        lines = source[:source.index('-- Addresses from the gym guides')]
        retire = source[source.index('local function retire('):source.index('return function(mod)')]
        calls = source[source.index('    retire(bundle,'):source.index('  end)\n  local originals')]
        source = lines + retire + 'return lines,Text,Space,function(bundle)\n' + calls + 'end\n'
    if name == 'machines':
        # The stock engine has none of the conversion's teaching hooks.
        # Expose the rules locally, without its legacy save migration or UI.
        source = source[:source.index('  -- Start legacy Cut users')] + source[source.index('  mod.hooks:wrap("party.field_moves"'):]
        source = source[:source.index('      afterMessage=function(done)')] + '      key=key}\n  end)\nend\n'
    if name == 'ai_items_runtime':
        # Guard effects, delayed plans and spending must all agree on owner.
        replace('a.id>1 and', 'api.owns(a) and', 2)
    if name == 'ground':
        replace('function Ground.stage(', 'Ground.leagueFloors=leagueFloors\nfunction Ground.stage(')
    if name == 'combat_audio':
        replace(" local Native=require('src.core.game3.audio')", "")
        source = 'local Native=...\n' + source
    if name == 'capture':
        source = 'local Music=...\n' + source
        replace('Audio.bookmarkBgm()', 'Music.hold(s)')
        replace('Audio.playSong(music.id,{bookmark=music})', 'Music.resume(s,music)')
    if name == 'safari_overworld':
        # Register hooks in main.lua, before the loader seals the registry.
        start = source.index("  mod.hooks:wrap('movement.speed'")
        end = source.index("  function api.hud", start)
        text = source[source.index("    local text=Space.ensureBundle(nil).text"):source.index("    game.safariWildlife=api")]
        source = source[:start] + "  api.free,api.enabled=free,enabled\n" + source[end:]
        replace("return function(mod,H,W,view,policy,C,bindings)", """
if ...=="text" then
  local _,mod=...
  mod.content.tokens:register('KANTO_SAFARI_CLOCK',function(game) return clockText(game.session) end)
  mod.events:on('game.ready',function()
""" + text + """
  end)
  return
end
return function(mod,H,W,view,policy,C,bindings)""")
        replace('safariWildlife', 'fieldRushWildlife', 6)

    if name == 'safari_wildlife':
        replace("local Battle=require('src.core.game3.battle')", "local Battle=...")
    if name == 'safari_habitat':
        replace("Collision.ledgeFacings(x,y)",
                'require("src.core.CollPermissions").isLedge(Collision.cell(x,y))')
    if name == 'safari_overworld_view':
        replace("local GameViewport=require('src.render.GameViewport')", "")
        replace("GameViewport.pixelDimensions()", "v.width,v.height")
        replace("local sheet=FieldEffects.loadSheet(", "local sheet=FieldEffects.loadSheet and FieldEffects.loadSheet(")
    if name == 'battle_region':
        # Pass two local compatibility tables, leaving stock collision and NPC
        # modules unchanged outside the region loader.
        for old, new in [('local Collision=require("src.core.game3.collision")',
                          'local Collision,Ghosts=...'),
                         ('local Ghosts=require("src.core.game3.ghosts")', '')]:
            replace(old, new)
    if name == 'ability_capsule':
        # Stock item effects work. Only the icon alias is conversion-specific.
        replacements = {
            'iconItem=ids.ITEM_X_SPECIAL, ': '',
            'mon.kantoPassiveId=new.id': 'if not mod.exports.setPassive(mon,new.id) then return "failed" end',
        }
        for old, new in replacements.items():
            replace(old, new)
    return source


def package(assets, engine):
    check_engine(engine)
    manifest = json.loads((assets / 'manifest.json').read_text())
    if (manifest['id'], manifest['version']) != ('kanto_field', '0.34.0'):
        raise ValueError("Expected the Kanto Field Battles 0.34.0 generated library")
    library = (assets / 'library.lua').read_text()
    parts = sorted(set(re.findall(r'"(field-[a-zA-Z_-]+-pack-[0-9]+[.]lua)"', library)))
    if not parts:
        raise ValueError("No generated move and sprite data found")

    # Package the release's local foe constructor verbatim. Battle.start normally
    # calls it after fading, too late to keep the player on the map.
    code = (engine / 'src/core/game3/battle/init.lua').read_text()
    start = code.index('local function foe_mon_from(')
    end = code.index('\nend\n',start)+5
    factory = ('local Damage=require("src.core.game3.battle.damage")\n'
               'local BattleProfile=require("src.core.game3.battle.profile")\n'
               + code[start:end]+'return foe_mon_from\n')
    OUTPUT.parent.mkdir(exist_ok=True)
    tmp=OUTPUT.with_suffix('.tmp')
    with zipfile.ZipFile(tmp,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=1) as z:
        for f in sorted((ROOT/'field_rush').iterdir()):
            if f.suffix in ('.lua','.json','.md'):
                z.write(f,f.name)
        z.writestr('stock_foe.lua',factory)
        for name in ['kernel','library',*MODULES]:
            z.writestr(name+'.lua',module_source(assets, name))
        for name in parts:
            z.write(assets / name, name)
        for file in ('single-seed.png', 'single-pin.png', 'shiny-stars.png'):
            z.write(assets / 'assets' / file, 'assets/' + file)
        for folder in ['body','effects','shiny']:
            images = sorted((assets / 'assets' / folder).glob('*.png'))
            if not images:
                raise ValueError(f"Missing generated {folder} sheets")
            for f in images:
                z.write(f, f.relative_to(assets).as_posix())
    os.replace(tmp, OUTPUT)
    print('Built',OUTPUT,OUTPUT.stat().st_size,flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--assets',type=Path,default=DEFAULT_ASSETS)
    p.add_argument('--engine',type=Path,default=ROOT/'.local/engine')
    a=p.parse_args()
    package(a.assets,a.engine)
