# Real Time Combat

Fight on the FireRed overworld. Move, aim, dodge and switch Pokémon while your opponents do the same. This standalone mod brings [Kanto Rush](https://github.com/imp-tea/kanto-rush) combat to [gen1recomp v0.4.20](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.20). FireRed still handles the story, party and saves.

**[Download Real Time Combat 0.9.0](https://github.com/imp-tea/real-time-combat/raw/refs/heads/main/dist/field_rush-0.9.0.zip)** · [SHA-256](dist/field_rush-0.9.0.zip.sha256) · [Installation](INSTALL.md) · [Player guide](docs/guide.md)

## Install

**FireRed only.** You need your own uncompressed US English v1.0 copies of FireRed and Pokémon Mystery Dungeon Red Rescue Team. The mod uses Red Rescue Team for combat sprites and effects. There is no Kanto Rush install or engine patch.

1. Download `field_rush-0.9.0.zip` above. Save the original ZIP and extract a copy. GitHub's **Code → Download ZIP** contains the development project.
2. Install [Python 3.11 or newer](https://www.python.org/downloads/). In the extracted `data_builder` folder, run **Build.cmd** on Windows, **Build.command** on macOS or `sh build.sh` on Linux. Select FireRed, then Red Rescue Team. The builder installs Pillow in its own environment and creates **combat.rtc** locally. Keep this file private.
3. Import FireRed in the stock launcher. Choose **Mods → Import mod .zip** and select the original ZIP. Open **Real Time Combat → Imported files (1 required)**, supply `combat.rtc` and enable it for FireRed.
4. Start in a separate save slot. Press **M** while standing still to inspect and assign moves. In battle, press **Z** through the opening messages, move with **WASD**, attack with **1–4** and dodge with **Space**.

See the [full controls](docs/guide.md#field-controls), [teaching rules](docs/guide.md#tms-hms-and-tutors) and [special encounters](docs/guide.md#special-encounters). The data builder runs once on a desktop. The installed mod plays without Python.

## Compatibility

- The mod uses API 3 and requests `engine_internals` to take over supported battles. It targets v0.4.20 and leaves the engine files untouched.
- Use the default flat renderer. Papermon HD-2D can clip fighters and bypass combat zoom. Other mods that replace battle startup, the Summary screen, audio playback or item 500 may conflict.
- Link battles, external partners and unsupported encounters remain turn-based. The field library covers the first 251 species. See the [remaining limitations](docs/guide.md#remaining-gaps).
- Upgrading from Field Rush preserves the mod ID `field_rush` for per-save assignments, passives and controls. Replace the old mod and supply the new combat data. Back up valuable saves before testing.

## Develop

Start with [building and testing](docs/guide.md#build-and-verify-locally). The [adapter](field_rush/main.lua), [combat code](combat/) and [data builder](data_builder/) live in this repository. [pack_field.py](pack_field.py) builds the public ZIP from source and a clean engine checkout. [Release instructions](docs/releasing.md) cover validation and publishing.

Share only the audited ZIP and checksum in `dist/`. Keep ROMs, generated data, saves, screenshots and local profiles out of Git.

## Credits

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

See the [license and additional terms](LICENSE.MD) and [modification notices](NOTICES.md).
