# Real Time Combat

Fight on the overworld and in arenas across Kanto and Hoenn. Move, aim, dodge and switch Pokémon while your opponents do the same. This standalone mod brings [Kanto Rush](https://github.com/imp-tea/kanto-rush) combat to [gen1recomp v0.4.24](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.24). Your game still handles the story, party and saves.

**[Download Real Time Combat 1.0.1](dist/real-time-combat-1.0.1.zip?raw=true)** · [SHA-256](dist/real-time-combat-1.0.1.zip.sha256) · [Installation](INSTALL.md) · [Player guide](docs/guide.md)

## Install

Choose **FireRed, LeafGreen, Ruby, Sapphire or Emerald**. You need your own uncompressed English game ROM supported by the engine and **Pokémon Mystery Dungeon Red Rescue Team** (USA/Australia). The mod uses Red Rescue Team for combat sprites and effects. There is no Kanto Rush install or engine patch.

1. Import your game in the launcher if you haven't already.
2. Download `real-time-combat-1.0.1.zip` above. Keep it zipped and choose **Mods → Import mod .zip** in the launcher. GitHub's **Code → Download ZIP** contains the development project.
3. Open **Real Time Combat → Imported files (1 required) → Choose file** and select **Red Rescue Team (.gba)**. Enable the mod for each game you want to play.
4. Launch your game. The mod prepares combat assets locally on first launch for each game. Progress is saved automatically and later launches use the cache.
5. Start in a separate save slot. Press **M** or **LB** on the field, even while moving, to inspect and assign moves. In battle, press **Z** through the opening messages, move with **WASD**, attack with **1–4** and dodge with **Space**.

**Upgrading from 0.9.1 through 1.0.0** — Import the new ZIP and accept replacement. The existing Red Rescue Team import and your move assignments carry over.

**Upgrading from 0.9.0** — Replace the old ZIP and select Red Rescue Team once in the mod's own import panel. No scripts, Python installation or `combat.rtc` are needed. The built-in PMD importer supplies sprites only, so this step also applies if you use Mystery Dungeon Follower.

See the [full controls](docs/guide.md#field-controls), [teaching rules](docs/guide.md#tms-hms-and-tutors) and [special encounters](docs/guide.md#special-encounters).

## Compatibility update in 1.0.1

This update lets you install newer gen1recomp 0.4.x patches without replacing the mod each time. Gameplay is unchanged from 1.0.0.

## New in 1.0.0

**Automatic battlefields** keep open fights on the map. When a corridor, crowded room or blocked opening leaves too little room to dodge, the battle moves to a temporary arena that fits the area. There are 14 procedural environments and 17 fixed Gym Leader courts across the five games.

Open **M → O → Battlefield** or **LB → Y → Battlefield** to choose Automatic, Always arenas or Overworld only. See the [arena guide](docs/guide.md#battlefields) for controls, hazards and the differences between games.

You can now assign moves directly from **Summary → Moves**, open Known Moves while walking and rescue Professor Birch in real time. Battles check that fighters can reach one another before placing them. The Hoenn HUD shows the selected item, and Ruby and Sapphire have fixes for text alignment and menu borders.

## Combat features

[64 moves](docs/guide.md#move-upgrades-in-094) have new animations and sound effects from Kanto Rush. Defense Curl doubles the power of the first roll in Rollout, Swords Dance cuts webs, and Splash can carry water to your landing. Leech Life also sends orbs back to the attacker only when it restores HP.

The mod supports all 386 Pokémon and includes Leaf Blade, Blaze Kick, Muddy Water, Assist, Bide, Magic Coat and Nature Power. The same Red Rescue Team import supplies all five games. Castform changes appearance in sun, rain and hail. Kanto retains its custom boss teams. Hoenn uses native trainer parties. You rescue Professor Birch in real time after choosing your starter. Wally’s catching tutorial stays turn-based. The engine handles the Safari Zone in every game. See [game coverage](docs/guide.md#game-coverage) for move and form limits.

## Compatibility

- The mod uses API 3 and requests `engine_internals` to take over supported battles. The launcher accepts v0.4.x starting with v0.4.20. The latest tested version is v0.4.24. Later patches may change engine internals.
- **Released 1.0.1** can clip fighters in Papermon HD-2D. Use the default flat renderer with that download.
- **On dev**, Papermon 1.14.1 and 1.14.2 can render singles and paired trainer battles in 3D on numbered Kanto routes and selected maps, including Viridian Forest, Mt. Moon, Kanto towns, all eight Kanto Gyms and the Pokémon League. Rocket Hideout and Silph Co. also support 3D reinforcement battles. Choose **M → O → Battlefield → Overworld only** to keep leader and League battles in their rooms. The camera supports fishing and surfing. Trees, ledges and grass can cover fighters, projectiles, beams, flames, splashes and throw trails. Other encounters and SuperVoxel69 use 2D combat and restore your field view afterward. See [mod compatibility](docs/mod-compatibility.md) for tested versions, Vivid Worlds encounters, both QoL packages and WoobOS. Mods that replace battle startup, Summary, audio playback or item 500 can still conflict.
- Link battles, external partners and unsupported encounters remain turn-based. The field library covers all 386 species through Gen 3. This does not change which Pokémon appear in the wild. See the [remaining limitations](docs/guide.md#remaining-gaps).
- The new ZIP name does not change your saves, passives or controls. Back up valuable saves before testing.

## Develop

Start with [building and testing](docs/guide.md#build-and-verify-locally). The [adapter](field_rush/main.lua), [combat code](combat/) and [in-game importer](field_rush/import/) live in this repository. [pack_field.py](pack_field.py) builds the public ZIP from source and a clean engine checkout. [Release instructions](docs/releasing.md) cover validation and publishing.

Share only the audited ZIP and checksum in `dist/`. Keep ROMs, generated data, saves, screenshots and local profiles out of Git.

## Credits

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

See the [license and additional terms](LICENSE.MD) and [modification notices](NOTICES.md).
