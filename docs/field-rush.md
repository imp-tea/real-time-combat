# Field Rush 0.3 for FireRed

This local prototype runs Kanto Rush combat in a stock gen1recomp v0.4.18 checkout. The two practice saves skip story setup. Use those saves for testing and keep the [mod ZIP](../build/field_rush.zip) private. It contains graphics and data derived from local game files.

## Play on this Mac

| Shortcut | Where to start |
| --- | --- |
| [Route 1 wild encounters](../Play-Field-Rush.command) | Choose **Continue** and walk through grass. You have all three level 10 starters and ten Poké Balls. Try **3** for Ember. |
| [Route 8 doubles](../Play-Route-8-Doubles.command) | Choose **Continue**. Face the twins and advance the dialogue with **Z**. You control Charmander and Squirtle fights alongside you. Try **E** to change targets and hold **3** for Flamethrower. |

The shortcuts use separate LÖVE profiles named `field-rush-firered-demo` and `field-rush-firered-doubles`. Their saves, settings and installed mods are separate from each other and from Kanto Rush. To repeat the twins battle, quit without saving and choose Continue again. A save from 0.2 may log a mod version warning on first load. Both original practice saves continued successfully in isolated copies.

## Known Moves and doubles

Press **M** or **LB** while standing still on the field or viewing a party member's Summary. Use Left and Right to change party members. The first four rows are the equipped inputs. Scroll to a move and press **1–4** or **LB/RB/LT/RT** to assign it. Moving a technique leaves its old slot empty. Use confirm and choose **View Details** to see stamina, cooldown, range and other properties. Back closes one level at a time.

The [move editor](../field_rush/book.lua) keeps the native party's moves and PP separate from field assignments. Until you assign a slot it uses supported native moves, falling back to the field learnset when necessary. The list includes Kanto Rush level-up techniques and supported native moves observed by the mod. Saved assignments and learned move history live under `session.modData.field_rush` and follow the individual across party slots. Use the normal save command to persist changes.

Press **P** or **Y** in Known Moves to choose the format for your next double battle. The default **2 vs 2** keeps an AI partner. **1 vs 2** puts one player-controlled fighter against both enemies, as in Kanto Rush's field pairs. FireRed's script still checks for two usable party members before a double battle. Both formats use the normal trainer payout. If there are separate opposing trainers, each can send out only their own reserves and awards their own prize.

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

[The battle adapter](../field_rush/field.lua) uses the generated Kanto Rush simulation and move data, including stamina, cooldowns, collisions, timed conditions, type passives, held items and projectile interactions. It advances combat at 120 steps per simulated second. Attacking leaves native PP intact. Kanto Rush's altered teams, encounter tables, world edits, travel and shiny odds are outside this mod.

* [The arena](../field_rush/arena.lua) uses Kanto Rush's connected outdoor region. It loads collision, ledges, water and blocking NPCs as fighters approach each map. The native renderer draws combatants in its normal elevation and foreground passes. The camera follows the lead and locked target. Trainers can step apart without moving the story's underlying event objects. The camera and trainers return when the battle ends.
* Water, grass, ledges and collision geometry come from the live maps. The simulation owns temporary surfaces, projectiles and breakable cover. A switch retains the battlefield and allows stamina recovery on the bench. The encounter's terrain changes expire at battle end.
* [Presentation](../field_rush/draw.lua) uses the original field actor and effects renderer, portrait panels, status cards, animated meters, move wheel and selectors. [Sound](../field_rush/sound.lua) uses the combat voice pool and imported sound recipes. The stock engine keeps control of music volume.
* [Opponent logic](../field_rush/opponent.lua) uses Kanto Rush's tactical decisions and classic fallback. The ally and foes target hostile fighters. A single trainer's two fighters share item stock. The highlighted enemy owns the opponent portrait. Additional bars show each fighter's HP. If the lead faints with multiple reserves available, choose a replacement. If only the ally remains, control passes to it.
* FireRed's helpers calculate EXP, teach moves, evolve party members, roll catches, store captures and award prizes. The mod confirms Master Ball use and runs Kanto Rush's ball throw, shakes, Pokédex registration and nickname flow. Choosing No keeps the species name. A full party sends the catch to the PC. The original completion callback applies trainer progress, resumes scripts and handles whiteouts or special losses.

## Special encounters

* FireRed starts Safari encounters and owns the trip's steps and Safari Balls. In a regular Safari encounter use **1** for bait, **2** for a rock, **4** or **X** for a ball. Hold **R** to leave. No party member fights or earns EXP.
* Against Tauros or Chansey, hold **1**, **2** or **4**, aim with **IJKL** or the right stick and release. Hold **3** to sneak. Dodge a charge with **Space**. The HUD shows anger, interest, catch and flight odds. The four controller slots use the same order as combat.
* In the Old Man's catching lesson, advance with **Z**, select with **Z/C**, throw with **X** and confirm after the fanfare. The demonstration leaves the party and Bag alone.
* Trainer Tower battles use the supplied team and skip ordinary EXP and prizes. The original script receives the result. In Pokémon Tower an unidentified ghost blocks attacks. Use the Silph Scope for the reveal. The ghost cannot be caught.

## How the handoff works

The mod requests `engine_internals`. [main.lua](../field_rush/main.lua) wraps the Gen 3 battle bridge in memory and temporarily intercepts `Battle.start` during a supported synchronous start. This retains the native party view and result callback. The temporary function is restored immediately. The mod pushes a battle screen, then pops it and reports `win`, `lose`, `catch`, `run` or `no_safari_balls` once. The engine checkout remains unmodified.

The adapter depends on private functions and the bridge's pending completion state. A different engine revision, a mod that defers battle startup or another wrapper on the same functions could change the result. The mod blocks saving during field combat. Runtime recovery attempts a native battle with surviving enemies. It cannot undo an inventory or reward operation already performed.

### Type passives

A temporary record supplies species, personality and both original trainer ID halves to Kanto Rush's resolver. The default is deterministic and consumes no gameplay RNG. The temporary battler's native ability is set to zero while the Pokémon's saved ability remains intact. Native battles retain that original ability. The Skills page draws a temporary copy with the field passive and its description.

Explicit choices live in `session.modData.field_rush.passives`. Their keys combine trainer ID, secret ID, personality and species. Party order does not matter. An evolved form gets its own roll, and exact clones share an override. The mod exports `passiveFor(mon)` and `setPassive(mon, id)` after the adapter initializes. The setter validates species eligibility outside combat. The Ability Capsule uses FireRed's item-effect API and costs 2,000 at the vitamin clerk on Celadon Department Store 5F. Use it on a party member outside combat to reroll a different passive. The mod aliases the X Special icon when drawing item 500.

## Verification and limits

The [driver](../tests/field.lua) uses isolated profiles. These checks cover different parts of the integration.

| Check | What it exercises |
| --- | --- |
| Native control and wild encounters | Walk through Route 1 grass with and without the ZIP, fight, flee, switch, lose, learn Ember, evolve, catch to the party or PC. The storage tests use Master Balls. |
| Real trainer scripts | Talk to a Viridian Forest trainer and Route 8's twins. Check EXP, money, defeated flags and field unlock. Switch targets in the doubles battle. |
| Scrolling | Position a fighter near Route 1's northern boundary, walk across it, verify camera displacement and an unchanged player location, then place the fighter in Cerulean to check distant map loading and camera centering. Flee and check restoration. The second check uses test placement in Cerulean. |
| Terrain | Use a simulated right trigger to fire Water Gun and check for wet ground. Separately, apply water and heat directly to real grass cells in the running simulation. Check steam, ignition, preservation through a switch, dousing, freezing and melting. |
| Scripted cases | Stage the native battle bridge arguments for an early rival loss, Snorlax, Articuno, the Tower ghost with and without the Silph Scope and a roaming beast. Verify the return and relevant save state. These fixtures skip the surrounding quests. |
| Passives | Choose a different passive, set Cinder Step and assign Ember to slot 2. Save, restart, reload and verify the slot and dodge trail. |
| Interfaces | Check Celadon shop stock, exercise the capsule effect, open the Skills and Known Moves screens, change the active party member, inspect a move and reassign Ember. Exercise the new key in combat and verify native PP and ability preservation. |
| Additional fixtures | Stage both Safari control schemes and a last-ball miss, verify the entrance warp, and test the catching tutorial, a generated Trainer Tower floor, two opposing trainers with reserves, one-on-two combat and a forced switch. The driver sets HP to zero for targeted KO checks. |

### Remaining gaps

* This is a FireRed-only experiment. Link battles, external partner battles, Poké Dude demonstrations and unsupported battle types stay native. Unsupported parties or maps without room can fall back too.
* Stock encounters still determine when combat starts. The conversion's roaming Safari wildlife and timer, random wild groups, modified encounter tables, scripted boss sequences, bespoke fishing entrances and complete story choreography are outside this version.
* The map graph comes from stock connections. The tests cover a small sample of routes, interiors, elevations and scripted trainer positions. The original trainer remains on the encounter map even if combat scrolls far away.
* Real-time moves use the generated combat library. The conversion's full TM economy, scripted move grants and tactical reserve decisions are incomplete. The two-trainer path skips AI item spending when it cannot distinguish inventories. Turn-based ball bonuses use elapsed combat time.
* The tests cover selected interactions. Full quest playthroughs, physical gamepads, a real shop purchase, all move combinations and coexistence with other mods still need playtesting. Item ID 500 and the wrapped functions can conflict with other mods.

## Build and verify locally

The packer reads the generated Kanto Field Battles 0.34.0 installation in the `kanto-rush-dev` profile and the stock foe constructor at gen1recomp revision `ef5998e416fdba9b3c2dd0e881c074df22596ca7`. The packaged mod needs no Kanto Rush installation at runtime. The build uses LÖVE 11.5 on macOS.

```sh
python3 pack_field.py
python3 verify_field.py --rom /path/to/FireRed.gba
```

Use `--cases double scroll terrain` for a shorter run. The verifier imports the ROM, installs the ZIP and launches each test separately. A requested reload test automatically creates its preceding save. Logs and screenshots go to `build/field/`. To create a practice profile on a Mac without one, use `--demo` or `--doubles-demo` separately. Both refuse to replace an existing profile. Rebuilding the ZIP alone leaves installed copies unchanged.
