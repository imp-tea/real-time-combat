# Field Rush 0.4 for FireRed

This local prototype runs Kanto Rush combat in a stock gen1recomp v0.4.18 checkout. The three practice saves skip story setup. Use those saves for testing and keep the [mod ZIP](../build/field_rush.zip) private. It contains graphics and data derived from local game files.

## Play on this Mac

| Shortcut | Where to start |
| --- | --- |
| [Route 1 wild encounters](../Play-Field-Rush.command) | Choose **Continue** and walk through grass. You have all three level 10 starters and ten Poké Balls. Try **3** for Ember. |
| [Route 8 doubles](../Play-Route-8-Doubles.command) | Choose **Continue**. Face the twins and advance the dialogue with **Z**. You control Charmander and Squirtle fights alongside you. Try **E** to change targets and hold **3** for Flamethrower. |
| [Safari wildlife](../Play-Safari.command) | Choose **Continue** at the gate. Walk up and accept the ₽500 admission fee with **Z**. Tap **3** to sneak. Hold **4**, aim with **IJKL** and release to throw. Quit without saving to repeat the visit. |

The shortcuts use separate LÖVE profiles named `field-rush-firered-demo`, `field-rush-firered-doubles` and `field-rush-firered-safari`. Their saves, settings and installed mods are separate from each other and from Kanto Rush. To repeat the twins battle, quit without saving and choose Continue again. An older save may log a mod version warning on first load. Both original practice saves continued successfully in isolated copies.

## Known Moves and doubles

Press **M** or **LB** while standing still on the field or viewing a party member's Summary. Use Left and Right to change party members. The first four rows are the equipped inputs. Scroll to a move and press **1–4** or **LB/RB/LT/RT** to assign it. Moving a technique leaves its old slot empty. Use confirm and choose **View Details** to see stamina, cooldown, range and other properties. Back closes one level at a time.

The [move editor](../field_rush/book.lua) keeps the native party's moves and PP separate from field assignments. Until you assign a slot it uses supported native moves, falling back to the field learnset when necessary. The list includes Kanto Rush level-up techniques and supported native moves observed by the mod. Saved assignments and learned move history live under `session.modData.field_rush` and follow the individual across party slots. Use the normal save command to persist changes.

When a battle unlocks a field technique, use Left or Right to choose a slot. Confirm with **Z** or leave it in Known Moves with **X**. Assignments take effect before the next opponent. The separate **FireRed move** prompt changes a native slot when all four are occupied. The mod listens for native teaching events, including machine and tutor moves, and remembers supported ones even if another move replaces them. Evolution carries known moves into the new form when the combat library supports them.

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

[The battle adapter](../field_rush/field.lua) uses the generated Kanto Rush simulation and move data, including stamina, cooldowns, collisions, timed conditions, type passives, held items and projectile interactions. It advances combat at 120 steps per simulated second. Attacking leaves native PP intact. FireRed supplies the encounter tables, map layouts, travel rules and shiny odds.

* [The arena](../field_rush/arena.lua) uses Kanto Rush's connected outdoor region. It loads collision, ledges, water and blocking NPCs as fighters approach each map. The native renderer draws combatants in its normal elevation and foreground passes. The camera follows the lead and locked target. Trainers can step apart without moving the story's underlying event objects. The camera and trainers return when the battle ends.
* Water, grass, ledges and collision geometry come from the live maps. The simulation owns temporary surfaces, projectiles and breakable cover. A switch retains the battlefield and allows stamina recovery on the bench. The encounter's terrain changes expire at battle end.
* [Presentation](../field_rush/draw.lua) uses the original field actor and effects renderer, portrait panels, status cards, animated meters, move wheel and selectors. [Sound](../field_rush/sound.lua) uses the combat voice pool and imported sound recipes. The stock engine keeps control of music volume.
* [Opponent logic](../field_rush/opponent.lua) uses Kanto Rush's tactical decisions and classic fallback. The ally and foes target hostile fighters. A single trainer's two fighters share item stock. Paired trainers have separate inventories. Tactical bosses can recall a fighter for a better matchup and hold the ace for last. The highlighted enemy owns the opponent portrait. Additional bars show each fighter's HP. If the lead faints with multiple reserves available, choose a replacement. If only the ally remains, control passes to it.
* FireRed's helpers calculate EXP, teach moves, evolve party members, roll catches, store captures and award prizes. The mod confirms Master Ball use and runs Kanto Rush's ball throw, shakes, Pokédex registration and nickname flow. Choosing No keeps the species name. A full party sends the catch to the PC. The original completion callback applies trainer progress, resumes scripts and handles whiteouts or special losses.

## Special encounters

### Safari Zone

A visit lasts **eight minutes** and starts with **30 Safari Balls**. Wildlife roams the Center, East, North and West maps. Water populations include fishing slots. Approach quietly from behind and aim at the body. A spotted animal can flee or swat away a frontal throw. A miss still costs a ball. FireRed handles admission, storage, retirement and the exit warp. No party member fights or earns EXP.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Bait | Hold 1 | Hold LB |
| Rock | Hold 2 | Hold RB |
| Toggle sneak | Tap 3 | Tap LT |
| Safari Ball | Hold 4 | Hold RT |
| Aim and throw | IJKL, then release the held key | Right stick, then release the held button |

Time passes in the rest houses. Dialogue, menus and catch sequences pause the clock. The mod suppresses random step battles and rod catches during outdoor visits. A direct battle request can still start the earlier Safari mode. Use **1** for bait, **2** for a rock, **4** or **X** for a ball and hold **R** to leave. In that mode Tauros and Chansey use aimed throws, hold-to-sneak on **3** and a dodge on **Space**.

### Wild groups, fishing and trainers

* Walking or surfing can put you against two or three wild opponents. At or below the area's highest level, the initial chances are 12% and 3%. They rise with your lead's level up to 30% and 10%. Repel and combat support can reduce the group. Press **E** or **B** to cycle the target before throwing. Catching one lets you keep fighting the others. Only knockouts earn EXP.
* A successful rod encounter starts with a leap from the water into a reachable landing spot. The simulation waits for the leap and camera pan. If a landing cannot be staged, FireRed can take over.
* The mod uses the authored field kits for 32 boss lineups, including rival variants, Gyms, the League and rematches. It checks the incoming roster before applying additions. Original trainer records, prizes and story completion stay with FireRed.
* A Rocket grunt with reserves can call for backup after three seconds if a teammate fainted or the active enemy team is at most half healthy and you have at least a ten percentage point health advantage. Calls are at least eight seconds apart. Up to three enemies can be active.
* In the Old Man's catching lesson, advance with **Z**, select with **Z/C**, throw with **X** and confirm after the fanfare. The demonstration leaves the party and Bag alone.
* Trainer Tower battles use the supplied team and skip ordinary EXP and prizes. The original script receives the result. In Pokémon Tower an unidentified ghost blocks attacks. Use the Silph Scope for the reveal. The ghost cannot be caught.

## How the handoff works

The mod requests `engine_internals`. [main.lua](../field_rush/main.lua) wraps the Gen 3 battle bridge in memory and temporarily intercepts `Battle.start` during a supported synchronous start. This retains the native party view and result callback. The temporary function is restored immediately. The mod pushes a battle screen, then pops it and reports `win`, `lose`, `catch`, `run` or `no_safari_balls` once. The engine checkout remains unmodified.

[Safari wildlife](../field_rush/park.lua) joins the native actor pass during a visit. The mod keeps populations in `session.modData.fieldRushWildlife` and the clock in `session.safari.secondsLeft`. Weak references identify walking and fishing encounters without modifying the returned encounter records.

The adapter depends on private functions and the bridge's pending completion state. A different engine revision, a mod that defers battle startup or another wrapper on the same functions could change the result. The mod blocks saving during field combat. Runtime recovery attempts a native battle with surviving enemies. It cannot undo an inventory or reward operation already performed.

### Type passives

A temporary record supplies species, personality and both original trainer ID halves to Kanto Rush's resolver. The default is deterministic and consumes no gameplay RNG. The temporary battler's native ability is set to zero while the Pokémon's saved ability remains intact. Native battles retain that original ability. The Skills page draws a temporary copy with the field passive and its description.

Explicit choices live in `session.modData.field_rush.passives`. Their keys combine trainer ID, secret ID, personality and species. Party order does not matter. An evolved form gets its own roll, and exact clones share an override. The mod exports `passiveFor(mon)` and `setPassive(mon, id)` after the adapter initializes. The setter validates species eligibility outside combat. The Ability Capsule uses FireRed's item-effect API and costs 2,000 at the vitamin clerk on Celadon Department Store 5F. Use it on a party member outside combat to reroll a different passive. The mod aliases the X Special icon when drawing item 500.

## Verification and limits

The [driver](../tests/field.lua) uses isolated profiles. These checks cover different parts of the integration.

| Check | What it exercises |
| --- | --- |
| Native control and wild encounters | Walk through Route 1 grass with and without the ZIP, fight, flee, switch, lose, learn Ember, evolve, catch to the party or PC. The storage tests use Master Balls. |
| New field cases | Seed two- and three-member groups on Route 1. Catch before and after a knockout and check EXP and party writeback. Trigger a rod encounter at a Pallet shoreline and check the frozen clock, landing and return. |
| Safari visit | Enter with the stock Safari helper. Check the roaming population, step suppression, bait, sneak and catch flow. The test positions an animal, forces a favorable roll and shortens the clock to check the native exit. The Safari demo test reloads at the gate, walks into the admission script and verifies payment and the visit reset. |
| Boss and team decisions | Speak to Brock, request a tactical switch, verify the ace and check script completion. Stage Lorelei at the bridge and check her six-member lineup. Lower a grunt's HP in the Rocket Hideout and wait for backup. These tests force knockouts. |
| Learning | Assign Ember to slot four on level-up. With four native moves, decline the field assignment and replace Toxic in FireRed. Verify Toxic stays equipped in combat. Teach and replace Flamethrower through native helpers and recover it in Known Moves. |
| Real trainer scripts | Talk to a Viridian Forest trainer and Route 8's twins. Check EXP, money, defeated flags and field unlock. Switch targets in the doubles battle. |
| Scrolling | Position a fighter near Route 1's northern boundary, walk across it, verify camera displacement and an unchanged player location, then place the fighter in Cerulean to check distant map loading and camera centering. Flee and check restoration. The second check uses test placement in Cerulean. |
| Terrain | Use a simulated right trigger to fire Water Gun and check for wet ground. Separately, apply water and heat directly to real grass cells in the running simulation. Check steam, ignition, preservation through a switch, dousing, freezing and melting. |
| Scripted cases | Stage the native battle bridge arguments for an early rival loss, Snorlax, Articuno, the Tower ghost with and without the Silph Scope and a roaming beast. Verify the return and relevant save state. These fixtures skip the surrounding quests. |
| Passives | Choose a different passive, set Cinder Step and assign Ember to slot 2. Save, restart, reload and verify the slot and dodge trail. |
| Interfaces | Check Celadon shop stock, exercise the capsule effect, open the Skills and Known Moves screens, change the active party member, inspect a move and reassign Ember. Exercise the new key in combat and verify native PP and ability preservation. |
| Additional fixtures | Stage both Safari control schemes and a last-ball miss, verify the entrance warp, and test the catching tutorial, a generated Trainer Tower floor, two opposing trainers with reserves, one-on-two combat and a forced switch. The driver sets HP to zero for targeted KO checks. |

### Remaining gaps

* This is a FireRed-only experiment. Link battles, external partner battles, Poké Dude demonstrations and unsupported battle types stay native. Unsupported parties or maps without room can fall back too.
* Stock scripts still control dialogue and progression. Kanto Rush's altered encounter tables, randomized rosters, full cutscene timing and scripted world edits are outside this version. Fishing uses the native bite sequence. The new test starts at a successful bite.
* The map graph comes from stock connections. The tests cover a small sample of routes, interiors, elevations and scripted trainer positions. The original trainer remains on the encounter map even if combat scrolls far away.
* Machine compatibility, consumption, scripted grants and teaching screens still follow FireRed. The field assignment prompt is simpler than Kanto Rush's Summary flow. Turn-based ball bonuses use elapsed combat time. Tactical switching, item use and group AI still need matchup testing.
* The tests cover selected interactions. Full quest playthroughs, physical gamepads, a real shop purchase, all move combinations and coexistence with other mods still need playtesting. Item ID 500 and the wrapped functions can conflict with other mods.

## Build and verify locally

The packer reads the generated Kanto Field Battles 0.34.0 installation in the `kanto-rush-dev` profile and the stock foe constructor at gen1recomp revision `ef5998e416fdba9b3c2dd0e881c074df22596ca7`. The packaged mod needs no Kanto Rush installation at runtime. The build uses LÖVE 11.5 on macOS.

```sh
python3 pack_field.py
python3 verify_field.py --rom /path/to/FireRed.gba
```

Use `--cases double scroll terrain` for a shorter run. The verifier imports the ROM, installs the ZIP and launches each test separately. A requested reload test automatically creates its preceding save. Logs and screenshots go to `build/field/`. To create a practice profile on a Mac without one, use `--demo`, `--doubles-demo` or `--safari-demo` separately. All three refuse to replace an existing profile. Rebuilding the ZIP alone leaves installed copies unchanged.

With a local profile installed, `luajit tests/field_rosters.lua "/path/to/profile"` checks every authored boss slot against its extracted FireRed trainer record. It verifies move mappings, original party order and ace placement. This check runs without playing the encounters.
