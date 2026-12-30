# Real Time Combat 1.1.0

## What’s new

- **Open party actions and start battles sooner.** RTC now loads the shared combat code during startup. This reduces the one-time pause when you first select a Pokémon or enter combat, with or without Papermon.
- **Fight in Papermon’s Kanto.** In FireRed and LeafGreen, select **3D** or **HGSS** with **F7** before a battle. The camera follows singles, doubles and packs through towns, caves, buildings and the Sevii Islands. Fighters and attacks pass behind scenery, and fighters wade into water.
- **Try all eight Kanto Gym Leader courts** and terrain-matched arenas in either Papermon mode. Leave **M → O → Battlefield** on **Automatic** for normal play. Choose **Overworld only** to fight in the original gym or **Always arenas** to try a generated battlefield.
- **Play alongside other mods.** Ordinary Vivid Worlds encounters can start real-time battles. RTC respects reusable TM settings in QoL Suite and QoL Comp and works with WoobOS party replacement. SuperVoxel69 returns to voxels after 2D combat.

All companion mods are optional. Use only one field renderer at a time. The flat view still works in all five games. Hoenn and unsupported camera setups use 2D combat. For tested versions and exceptions, see [mod compatibility](https://github.com/imp-tea/real-time-combat/blob/main/docs/mod-compatibility.md).

## Install or update

We recommend [gen1recomp v0.4.26](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.26). The launcher accepts 0.4.x from 0.4.20 onward. You need your own uncompressed copies of an English **FireRed, LeafGreen, Ruby, Sapphire or Emerald** ROM supported by the engine and **Pokémon Mystery Dungeon Red Rescue Team** (USA/Australia, 32 MiB). Both game files stay on your device.

1. Import your game in the launcher. Skip this step if it is already playable.
2. Download **real-time-combat-1.1.0.zip** under **Assets** on the [release page](https://github.com/imp-tea/real-time-combat/releases/tag/v1.1.0). Keep it zipped. Choose **Mods → Import mod .zip** and select that file. If you already have Real Time Combat, replace the installed version.
3. Select **Real Time Combat → Imported files (1 required) → Choose file**. Select your **Red Rescue Team `.gba`**. The launcher checks the file and keeps a private copy for the mod.
4. Enable the mod for your chosen game. It needs `engine_internals` to run the encounter system. If you use Papermon, we recommend **1.15.2**.
5. Launch your game. **Preparing combat assets** runs before the title screen. The first launch can take a few minutes. Completed work is saved and resumes if you close the game. Later launches load the local cache. Each game builds its own cache using the same Red Rescue Team import.
6. Start with a separate save slot. Press **M** or **LB** to choose moves, even while walking. Press **B** or **Start** to close the list. In battle, advance messages with **Z**, move with **WASD**, dodge with **Space** and attack with **1–4**.

## Updating or troubleshooting

- **Upgrading from 0.9.1 through 1.0.1** — Replace the mod in step 2. Skip step 3 if Red Rescue Team is already listed as imported. Your controls and move assignments carry over. RTC can reuse your 1.0.1 asset cache.
- **Upgrading from 0.9.0** — Keep your saves and choose the Red Rescue Team ROM in step 3. You can skip the old builder and `combat.rtc` entirely.
- **Already imported PMD for another mod** — Select the ROM once for Real Time Combat too. The shared sprite pack omits attack effects and move data.
- **The launcher asks for combat.rtc** — Verify that the installed mod says 1.1.0. Import the release ZIP above and accept replacement.
- **File rejected** — Unzip the game file and check its version. Blue Rescue Team and other regional or modified dumps are unsupported.
- **Setup paused** — Check free disk space, then press **R** or controller **A** to retry. If a game file is missing, reimport the affected game from the launcher. Restarting the game repairs incomplete or damaged cache entries.

Keep ROMs, imported files and generated assets private. See the [player guide](https://github.com/imp-tea/real-time-combat/blob/main/docs/guide.md) for controls and compatibility.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)
