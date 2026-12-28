# Real Time Combat

Battle directly on the FireRed overworld. Move, aim, dodge and switch Pokémon in real time while FireRed handles story progress, the party and saves. This mod brings the combat system from [Kanto Rush](https://github.com/imp-tea/kanto-rush) to the unmodified [gen1recomp v0.4.18](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.18) engine.

**Version 0.8.0 · FireRed only · Local development build**

## Play

Use a separate save. The mod requests `engine_internals` and depends on the battle and rendering code in v0.4.18. Once you have built the ZIP, import `build/real-time-combat.zip` in the engine's mod manager and enable **Real Time Combat** for FireRed. The mod runs without a Kanto Rush installation.

The previous name was Field Rush. The mod still uses `field_rush` as its ID so existing assignments, controls and type passives stay associated with your save. The two names refer to the same mod.

For practice on a configured Mac, open a shortcut and choose **Continue**.

| Shortcut | First thing to try |
| --- | --- |
| [Route 1](Play-Real-Time-Combat.command) | Walk into grass, press **Z** through the introduction, then use **3** for Ember. |
| [Route 8 doubles](Play-Route-8-Doubles.command) | Challenge the twins. Press **E** to change targets. |
| [Safari Zone](Play-Safari.command) | Enter the park. Hold **4**, aim with **IJKL** and release to throw. |

Use **WASD** to move and **Space** to dodge. Press **M** outside combat to inspect moves and **O** from there for Battle Options. The [guide](docs/guide.md) covers [controls](docs/guide.md#field-controls), [teaching](docs/guide.md#tms-hms-and-tutors), [encounters](docs/guide.md#special-encounters) and [known limitations](docs/guide.md#remaining-gaps).

## Develop

The [mod entry point](field_rush/main.lua) handles battle takeover and return. The [field adapter](field_rush/field.lua) runs combat. The [packer](pack_field.py) combines these sources with the combat library and graphics generated locally by Kanto Rush. See [build and verification](docs/guide.md#build-and-verify-locally) for prerequisites and practice profile setup.

From a configured checkout, run the following commands to build, verify the package and exercise a native control encounter, a wild victory and a trainer battle.

```sh
python3 pack_field.py
python3 tests/field_package.py
python3 verify_field.py --rom "/path/to/FireRed.gba" --cases control win trainer
```

Keep ROMs, generated game data, graphics, saves, screenshots and the built ZIP private. The repository contains the mod source and tests. Local dependencies and outputs live under `.local/` and `build/`.

## Credits

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

The standalone mod adapts Kanto Rush combat for stock FireRed. On December 27, 2026, the Field Rush 0.8 work was moved into this project with a new display name, build paths and isolated practice profiles. See the [license and additional terms](LICENSE.MD) and [Kanto Rush notices](https://github.com/imp-tea/kanto-rush/blob/main/LICENSE.MD).
