# Install Real Time Combat 0.9.4

Version 0.9.4 brings [64 move upgrades](https://github.com/imp-tea/real-time-combat/blob/v0.9.4/docs/guide.md#move-upgrades-in-094) from Kanto Rush. Watch for the new windups, guard reactions and healing effects. Use Swords Dance to cut webs or jump from water with Splash to put out a nearby fire.

Use [gen1recomp v0.4.21](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.21) or v0.4.20. You need your own uncompressed copies of an English **FireRed, LeafGreen, Ruby, Sapphire or Emerald** ROM supported by the engine and **Pokémon Mystery Dungeon Red Rescue Team** (USA/Australia, 32 MiB). Both game files stay on your device.

1. Import your game in the launcher. Skip this step if it is already playable.
2. Keep `real-time-combat-0.9.4.zip` intact. Choose **Mods → Import mod .zip** and select that file. If you already have Real Time Combat, replace the installed version.
3. Select **Real Time Combat → Imported files (1 required) → Choose file**. Select your **Red Rescue Team `.gba`**. The launcher checks the file and keeps a private copy for the mod.
4. Enable the mod for your chosen game. It needs `engine_internals` to run the encounter system. Keep the default flat renderer enabled.
5. Launch your game. **Preparing combat assets** runs before the title screen. The first launch can take a few minutes. Completed work is saved and resumes if you close the game. Later launches load the local cache. Each game builds its own cache using the same Red Rescue Team import.
6. Start with a separate save slot. Stand still and press **M** to choose moves. In battle, advance messages with **Z**, move with **WASD**, dodge with **Space** and attack with **1–4**.

## Updating or troubleshooting

- **Upgrading from 0.9.1 through 0.9.3** — Replace the mod in step 2. Skip step 3 if Red Rescue Team is already listed as imported. Your controls and move assignments carry over. The mod rebuilds its combat data once per game for the new move rules.
- **Upgrading from 0.9.0** — Keep your saves and choose the Red Rescue Team ROM in step 3. You can skip the old builder and `combat.rtc` entirely.
- **Already imported PMD for another mod** — Select the ROM once for Real Time Combat too. The shared sprite pack omits attack effects and move data.
- **The launcher asks for combat.rtc** — Verify that the installed mod says 0.9.4. Import the release ZIP above and accept replacement.
- **File rejected** — Unzip the game file and check its version. Blue Rescue Team and other regional or modified dumps are unsupported.
- **Setup paused** — Check free disk space, then press **R** or controller **A** to retry. If a game file is missing, reimport the affected game from the launcher. Restarting the game repairs incomplete or damaged cache entries.

Keep ROMs, imported files and generated assets private. See the [player guide](https://github.com/imp-tea/real-time-combat/blob/main/docs/guide.md) for controls and compatibility.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)
