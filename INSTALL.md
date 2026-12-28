# Install Real Time Combat

Use [gen1recomp v0.4.20](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.20) and your own uncompressed US English v1.0 copies of **FireRed** and **Mystery Dungeon Red Rescue Team**. FireRed supplies the game. Red Rescue Team supplies combat poses and effects.

1. Keep the downloaded `field_rush-0.9.0.zip` intact. Extract a copy in a writable folder.
2. Install [Python 3.11 or newer](https://www.python.org/downloads/). Open `data_builder` in the extracted copy. Run **Build.cmd** on Windows, **Build.command** on macOS or `sh build.sh` on Linux. The script installs Pillow in a local virtual environment. First setup needs internet access for that dependency. You can also run `python3 setup_data.py` in this folder.
3. Select your FireRed file, then Red Rescue Team. Wait for **Ready**. Keep the resulting `data_builder/combat.rtc` private. The builder reads both files locally and leaves the originals intact.
4. Import FireRed in the stock launcher. Choose **Mods → Import mod .zip** and select the original ZIP. Open **Real Time Combat → Imported files (1 required)** and choose `combat.rtc`. Enable it for FireRed and start with a separate save slot. Granting `engine_internals` lets the mod take over supported battles.
5. Press **M** on the field to see Known Moves. In battle, advance messages with **Z**, move with **WASD**, dodge with **Space** and attack with **1–4**.

If the launcher still asks for combat data, select the generated `.rtc` file under **Imported files**. Rebuild with this version if you see an invalid data message. Keep the default flat renderer enabled. Learn more in the [player guide](https://github.com/imp-tea/real-time-combat/blob/main/docs/guide.md).

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)
