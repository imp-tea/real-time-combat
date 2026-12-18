# Field Rush 0.2 for FireRed

This local prototype runs Kanto Rush combat in a stock gen1recomp v0.4.18 checkout. The two practice saves skip story setup. Use those saves for testing and keep the [mod ZIP](../build/field_rush.zip) private. It contains graphics and data derived from local game files.

## Play on this Mac

| Shortcut | Where to start |
| --- | --- |
| [Route 1 wild encounters](../Play-Field-Rush.command) | Choose **Continue** and walk through grass. You have all three level 10 starters and ten Poké Balls. Try **3** for Ember. |
| [Route 8 doubles](../Play-Route-8-Doubles.command) | Choose **Continue**. Face the twins and advance the dialogue with **Z**. You control Charmander and Squirtle fights alongside you. Try **E** to change targets and hold **3** for Flamethrower. |

The shortcuts use separate LÖVE profiles named `field-rush-firered-demo` and `field-rush-firered-doubles`. Their saves, settings and installed mods are separate from each other and from Kanto Rush. To repeat the twins battle, quit without saving and choose Continue again.

## Field controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | WASD or arrows | Left stick |
| Aim independently | IJKL | Right stick |
| Toggle lock / cycle target | Q / E | Right stick click / B |
| Move slots 1–4 | 1, 2, 3, 4 | LB, RB, LT, RT |
| Dodge or backstep | Space | A |
| Select reserve / switch | [ or ] / Tab | D-pad left or right / Y |
| Select item / use | Z or C / X | D-pad up or down / X |
| Pause | P or Esc | Start |
| Flee a wild encounter | Hold R for one second | Hold Back for one second |

**Z and X have changed since 0.1.** In combat they operate the Bag. Inside the pause menu use the arrows to browse, Z to choose and X to go back. Native dialogue still uses Z to advance. The verifier sends simulated gamepad actions through the engine. A physical controller has yet to be tested.

## What the mod owns

[The battle adapter](../field_rush/field.lua) uses the generated Kanto Rush simulation and move data, including stamina, cooldowns, collisions, timed conditions, type passives, held items and projectile interactions. It advances combat at 120 steps per simulated second. Attacking leaves native PP intact. It uses the supported moves in each FireRed Pokémon's existing loadout. Kanto Rush's altered teams, encounter tables, world edits, travel and shiny odds are outside this mod.

* [The arena](../field_rush/arena.lua) includes the encounter map and directly connected neighbors. The camera pans with the controlled fighter. The trainer and paused story remain on the original map. Fleeing or finishing restores the field camera.
* Water, grass, ledges and collision geometry come from the live maps. The simulation owns temporary surfaces, projectiles and breakable cover. A switch retains the battlefield and allows stamina recovery on the bench. The encounter's terrain changes expire at battle end.
* [Presentation](../field_rush/draw.lua) uses the original field actor and effects renderer, portrait panels, status cards, animated meters, move wheel and selectors. [Sound](../field_rush/sound.lua) uses the combat voice pool and imported sound recipes. The stock engine keeps control of music volume.
* [Opponent logic](../field_rush/opponent.lua) uses Kanto Rush's tactical decisions and classic fallback. In a native trainer double, the kernel controls the second friendly Pokémon. Each side can have two active fighters. The highlighted enemy owns the opponent portrait. Extra bars show all four fighters' HP.
* FireRed's helpers calculate EXP, teach moves, evolve party members, roll catches, store captures and award prizes. The mod runs Kanto Rush's ball throw and shake animation. The original completion callback applies trainer progress, resumes scripts and handles whiteouts or special losses.

## How the handoff works

The mod requests `engine_internals`. [main.lua](../field_rush/main.lua) wraps the Gen 3 battle bridge in memory and temporarily intercepts `Battle.start` during a supported synchronous start. This retains the native party view and result callback. The temporary function is restored immediately. The mod pushes a battle screen, then pops it and reports `win`, `lose`, `catch` or `run` once. The engine checkout remains unmodified.

The adapter depends on private functions and the bridge's pending completion state. A different engine revision, a mod that defers battle startup or another wrapper on the same functions could change the result. The mod blocks saving during field combat. Runtime recovery attempts a native battle with surviving enemies. It cannot undo an inventory or reward operation already performed.

### Type passives

A temporary record supplies species, personality and both original trainer ID halves to Kanto Rush's resolver. The default is deterministic and consumes no gameplay RNG. The temporary battler's native ability is set to zero while the Pokémon's saved ability remains intact. Native battles and Summary still use that original ability.

Explicit choices live in `session.modData.field_rush.passives`. Their keys combine trainer ID, secret ID, personality and species. Party order does not matter. An evolved form gets its own roll, and exact clones share an override. The mod exports `passiveFor(mon)` and `setPassive(mon, id)` after the adapter initializes. The setter validates species eligibility outside combat. Ability Capsule selection and displaying the passive on the native Summary screen remain open work.

## Verification and limits

The [driver](../tests/field.lua) uses isolated profiles. These checks cover different parts of the integration.

| Check | What it exercises |
| --- | --- |
| Native control and wild encounters | Walk through Route 1 grass with and without the ZIP, fight, flee, switch, lose, learn Ember, evolve, catch to the party or PC. The storage tests use Master Balls. |
| Real trainer scripts | Talk to a Viridian Forest trainer and Route 8's twins. Check EXP, money, defeated flags and field unlock. Switch targets in the doubles battle. |
| Scrolling | Position a fighter near Route 1's northern boundary, walk across it, verify camera displacement and an unchanged player location, then flee and check restoration. |
| Terrain | Use a simulated right trigger to fire Water Gun and check for wet ground. Separately, apply water and heat directly to real grass cells in the running simulation. Check steam, ignition, preservation through a switch, dousing, freezing and melting. |
| Scripted cases | Stage the native battle bridge arguments for an early rival loss, Snorlax, Articuno, the Tower ghost with and without the Silph Scope and a roaming beast. Verify the return and relevant save state. These fixtures skip the surrounding quests. |
| Passives | Change a non-default passive to Cinder Step, save, restart, reload and check the trail after dodging. |

### Remaining gaps

* The arena covers one connection outward. Neighbor NPC collision and foreground depth ordering are approximate. The trainer stays in place. Kanto Rush's full camera choreography, trainer retreat, send-out and scripted boss scenes remain incomplete.
* Safari, the Old Man tutorial, link play, two separate opposing trainers, partner battles and facility-specific fights stay native. Unsupported parties and maps without room can fall back too. Full story and other-mod compatibility need playtesting.
* The second friendly fighter uses simpler AI. Tactical bench decisions, all move and item combinations, forced replacements, status interactions and four-way targeting have not been exhaustively checked. Capturing skips nicknames and uses elapsed time to approximate turn-based ball bonuses. The real-time move editor and custom learnsets are outside this build.

## Build and verify locally

The packer reads the generated Kanto Field Battles 0.34.0 installation in the `kanto-rush-dev` profile and the stock foe constructor at gen1recomp revision `ef5998e416fdba9b3c2dd0e881c074df22596ca7`. The packaged mod needs no Kanto Rush installation at runtime. The build uses LÖVE 11.5 on macOS.

```sh
python3 pack_field.py
python3 verify_field.py --rom /path/to/FireRed.gba
```

Use `--cases double scroll terrain` for a shorter run. The verifier imports the ROM, installs the ZIP and launches each test separately. A requested reload test automatically creates its preceding save. Logs and screenshots go to `build/field/`. To create a practice profile on a Mac without one, use `--demo` or `--doubles-demo` separately. Both refuse to replace an existing profile. Rebuilding the ZIP alone leaves installed copies unchanged.
