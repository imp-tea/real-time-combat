"""Build the local FireRed demo from a read-only Kanto Rush asset installation."""
from pathlib import Path
import argparse
import json
import os
import re
import subprocess
import zipfile

REVISION = 'ef5998e416fdba9b3c2dd0e881c074df22596ca7'
ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / 'build/field_rush.zip'
MODULES = """stamina balance damage conditions loadout native_move misty_stats misty_palettes
machines ability_capsule move_summaries summary_moves type_passives fire_flying_passives grass_poison_passives ground_rock_passives ice_psychic_passives
bug_ghost_passives dragon_dark_passives steel_passives surfaces clashes status_timing
emitters flames flame_sources water_moves channel move_revision early_moves shot_moves setup_moves tactics_moves zone_moves trick_moves finisher_moves moon_moves
encounters shiny_appearance ground ground_terrain ground_zones battle_region water ledges rock_terrain
vines electric electric_moves momentum_moves complex_moves erika_moves celadon_moves
vermilion_moves scope_moves surge_finale battle_flow roster_moves held_items
items transfer impact battle_clock view cinematic aim_indicator attack_indicator sprite_fitting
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
    source = (assets / (name + '.lua')).read_text()

    def replace(old, new, count=1):
        nonlocal source
        if source.count(old) != count:
            raise ValueError(f"Unrecognized {name} source near {old!r}")
        source = source.replace(old, new)

    if name in ('rival_tutorial', 'tower_ghost'):
        replace('s.game.session.modData', 's.game.session.modData.field_rush', 2 if name == 'rival_tutorial' else 3)
    if name == 'cinematic':
        # The stock growth window advances through input, not advance().
        replace("StatGrowth.advance()", "StatGrowth.handleInput({wasPressed=function(_,key)return key=='a' end})")
    if name == 'machines':
        # The stock engine has none of the conversion's teaching hooks.
        # Expose the rules locally, without its legacy save migration or UI.
        source = source[:source.index('  -- Old tutors')] + source[source.index('  mod.hooks:wrap("party.field_moves"'):]
        source = source[:source.index('      afterMessage=function(done)')] + '      key=key}\n  end)\nend\n'
    if name == 'ai_items_runtime':
        # Guard effects, delayed plans and spending must all agree on owner.
        replace('a.id>1 and', 'api.owns(a) and', 2)
    if name == 'capture':
        replace('Audio.bookmarkBgm()', '{id=Audio.currentSong()}')
    if name == 'safari_overworld':
        # Register hooks in main.lua, before the loader seals the registry.
        start = source.index("  mod.hooks:wrap('movement.speed'")
        end = source.index("  function api.hud", start)
        text = source[source.index("    local text=Space.ensureBundle(nil).text"):source.index("    game.safariWildlife=api")]
        source = source[:start] + "  api.free,api.enabled=free,enabled\n" + source[end:]
        replace("return function(mod,H,W,view,policy,C)", """
if ...=="text" then
  local _,mod=...
  mod.content.tokens:register('KANTO_SAFARI_CLOCK',function(game) return clockText(game.session) end)
  mod.events:on('game.ready',function()
""" + text + """
  end)
  return
end
return function(mod,H,W,view,policy,C)""")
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
    # The original field controller only drives opponents of actor one.
    # Resolve observers through the kernel when either side has a partner.
    if name == 'wild_ai':
        old = 'local a,target=actor or w.actors[2],w.actors[1]'
        replace(old, 'local a=actor or w.actors[2];local target=sim.target(w,a);if not target then return {} end')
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
    p.add_argument('--assets',type=Path,default=Path.home()/'Library/Application Support/LOVE/kanto-rush-dev/mods/kanto_field')
    p.add_argument('--engine',type=Path,default=ROOT/'.local/engine')
    a=p.parse_args()
    package(a.assets,a.engine)
