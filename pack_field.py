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
type_passives fire_flying_passives grass_poison_passives ground_rock_passives ice_psychic_passives
bug_ghost_passives dragon_dark_passives steel_passives surfaces clashes status_timing
emitters flames flame_sources water_moves channel move_revision early_moves shot_moves setup_moves tactics_moves zone_moves trick_moves finisher_moves moon_moves
ground ground_terrain ground_zones battle_region water ledges rock_terrain
vines electric electric_moves momentum_moves complex_moves erika_moves celadon_moves
vermilion_moves scope_moves surge_finale battle_flow roster_moves held_items
items transfer impact battle_clock view cinematic aim_indicator attack_indicator sprite_fitting
hud_style combat_controls portrait_hud status_hud hud_visibility combat_meters confusion_view
tutorial_highlight tower_ghost vfx vfx_feedback
ai_model ai_effects ai_actions ai_fields ai_control ai_zones ai_copying ai_survival ai_conditions
ai_strikes ai_mobility ai_areas ai_reactive ai_team ai_groups ai_passives ai_trial tactical_ai
ai_behavior ai_prediction wild_ai leaders ai_items ai_items_runtime
combat_sound_bank combat_audio_profiles combat_audio combat_sound_pool combat_audio_auto capture""".split()


def check_engine(engine):
    def git(*args):
        return subprocess.check_output(["git", "-C", engine, *args], text=True).strip()

    if git("rev-parse", "HEAD") != REVISION or git("status", "--porcelain"):
        raise RuntimeError("Expected the clean v0.4.18 engine")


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
            z.write(assets/(name+'.lua'),name+'.lua')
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
