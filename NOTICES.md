# Real Time Combat

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

The mod uses the GPLv3 license with the additional terms in [LICENSE.MD](LICENSE.MD). It includes the stock opponent constructor shared by gen1recomp v0.4.20 and v0.4.21, along with the modified battle damage calculator from [Kanto Rush](https://github.com/imp-tea/kanto-rush). The proprietary launcher is excluded.

On December 27, 2026 the Field Rush project became Real Time Combat. The standalone adaptation connects Kanto Rush combat to the stock FireRed battle bridge, rendering, audio, menus and saves. Version 0.9.0 separates private combat data from the mod. The combat modules, simulation kernel, Python extraction code and move rules come from the author's Kanto Rush 0.34.0 development tree. The optional developer reference builder uses Pillow, installed separately under its own license.

Version 0.9.1 moves extraction into the mod. The new Lua importer uses the stock engine’s PMD and FireRed readers and the project’s combat rules. It follows the in-launcher installation pattern used by [Vivid Worlds](https://github.com/poooooby/wilds-of-hoenn).

Version 0.9.4 adapts the move rules, visual effects, sound cue assignments and battle tests from Kanto Rush revision `9524a3a`. The mod plays sound effects from the locally imported game.

Version 0.9.5 uses Game3’s battle and teaching APIs, import markers, portrait textures and shiny animation pack. The mod prepares its field sprites on the player's device.

Version 1.0.0 adds original arena layouts, procedural terrain, Gym Leader courts and battle-only rendering. Compatible floor tiles and trainer sprites are drawn from the active game at runtime. Ruby and Sapphire can reuse bag icons cached locally while playing Emerald, FireRed or LeafGreen.

No rights to third-party games, artwork, audio or trademarks are granted. Game files and their extracted contents remain with the player.
