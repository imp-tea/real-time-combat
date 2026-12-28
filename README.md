# Real Time Combat

Fight on the FireRed overworld. Move, aim, dodge and switch Pokémon while your opponents do the same. This standalone mod brings [Kanto Rush](https://github.com/imp-tea/kanto-rush) combat to [gen1recomp v0.4.20](https://github.com/bryanthaboi/gen1recomp/releases/tag/v0.4.20). FireRed still handles the story, party and saves.

**[Download Real Time Combat 0.9.2](https://github.com/imp-tea/real-time-combat/raw/refs/heads/main/dist/field_rush-0.9.2.zip)** · [SHA-256](dist/field_rush-0.9.2.zip.sha256) · [Installation](INSTALL.md) · [Player guide](docs/guide.md)

## Install

**FireRed only.** You need your own uncompressed US English v1.0 copies of FireRed and Pokémon Mystery Dungeon Red Rescue Team. The mod uses Red Rescue Team for combat sprites and effects. There is no Kanto Rush install or engine patch.

1. Import FireRed in the launcher if you haven't already.
2. Download `field_rush-0.9.2.zip` above. Keep it zipped and choose **Mods → Import mod .zip** in the launcher. GitHub's **Code → Download ZIP** contains the development project.
3. Open **Real Time Combat → Imported files (1 required) → Choose file** and select **Red Rescue Team (.gba)**. Enable the mod for FireRed.
4. Launch FireRed. The mod prepares combat assets on your device before the title screen. Progress is saved automatically and later launches use the cache.
5. Start in a separate save slot. Press **M** while standing still to inspect and assign moves. In battle, press **Z** through the opening messages, move with **WASD**, attack with **1–4** and dodge with **Space**.

**Upgrading from 0.9.1** — Import the new ZIP and accept replacement. The existing Red Rescue Team import and your move assignments carry over.

**Upgrading from 0.9.0** — Replace the old ZIP and select Red Rescue Team once in the mod's own import panel. No scripts, Python installation or `combat.rtc` are needed. The built-in PMD importer supplies sprites only, so this step also applies if you use Mystery Dungeon Follower.

See the [full controls](docs/guide.md#field-controls), [teaching rules](docs/guide.md#tms-hms-and-tutors) and [special encounters](docs/guide.md#special-encounters).

## Compatibility

- The mod uses API 3 and requests `engine_internals` to take over supported battles. It targets v0.4.20 and leaves the engine files untouched.
- Use the default flat renderer. Papermon HD-2D can clip fighters. Other mods that replace battle startup, the Summary screen, audio playback or item 500 may conflict.
- Link battles, external partners and unsupported encounters remain turn-based. The field library covers the first 251 species. See the [remaining limitations](docs/guide.md#remaining-gaps).
- Upgrading from Field Rush preserves the mod ID `field_rush` for per-save assignments, passives and controls. Replace the old mod and select Red Rescue Team. Back up valuable saves before testing.

## Develop

Start with [building and testing](docs/guide.md#build-and-verify-locally). The [adapter](field_rush/main.lua), [combat code](combat/) and [in-game importer](field_rush/import/) live in this repository. [pack_field.py](pack_field.py) builds the public ZIP from source and a clean engine checkout. [Release instructions](docs/releasing.md) cover validation and publishing.

Share only the audited ZIP and checksum in `dist/`. Keep ROMs, generated data, saves, screenshots and local profiles out of Git.

## Credits

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

See the [license and additional terms](LICENSE.MD) and [modification notices](NOTICES.md).
