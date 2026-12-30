# Real Time Combat 1.1.0 for Gen 3

[Install the mod](../INSTALL.md) with gen1recomp v0.4.26 or another 0.4.x release from v0.4.20 onward. Use a separate save slot. Give the mod your Red Rescue Team `.gba` through **Imported files**. The game prepares graphics and combat records locally on first launch, with automatic resume.

## Game coverage

Choose FireRed, LeafGreen, Ruby, Sapphire or Emerald in the launcher. Import Red Rescue Team once for Real Time Combat, then enable the mod for your chosen games. Each game prepares a separate local cache. Changing ROM revisions can also trigger preparation.

All five games can use fighters from National Dex 1–386. The mod leaves encounter tables, starter choices and availability in the hands of the game and other mods. A FireRed party can use a Hoenn Pokémon without installing another game. The importer uses the active game's native species IDs for the portrait palettes, evolutions and compatible tutor moves. It selects Deoxys's Attack form in FireRed, Defense in LeafGreen, Speed in Emerald and Normal in Ruby and Sapphire. Castform’s field animations and HUD portrait change with combat weather. Sun, rain and hail use its Sunny, Rainy and Snowy forms. Other conditions use its normal form. This visual change leaves combat types, stats and Weather Ball damage rules intact.

The Hoenn expansion includes 29 [field move rules](../data_builder/hoenn.py). The field catalog has 353 distinct moves in Kanto and 350 in Hoenn, where the three Cape Brink lessons are unavailable. Field learnsets follow Red Rescue Team with supported native teaching and inheritance. Individual games can differ in which techniques are available.

The Kanto examples below describe FireRed unless otherwise stated. LeafGreen shares the Kanto boss teams. The engine handles Safari Zone visits and encounters in all five games. Hoenn keeps the original trainer rosters and skips Kanto-specific dialogue, shops, reinforcements and boss additions. After you choose a starter, you rescue Professor Birch in real time against a level 2 Poochyena in Ruby and Sapphire or Zigzagoon in Emerald. You can’t run or catch the attacker. Wally’s catching tutorial and unsupported special formats use native battles. Use **M** or **LB** to check your field moves and passives.

### Move upgrades in 0.9.4

These 64 existing moves have new animations and sound effects. Watch the windup to anticipate a move. When Snatch steals a boost, the effect follows the fighter who receives it. A guard flashes when it stops a hit, and Wish shows its healing effect on the fighter in the slot when it resolves.

| Group | Moves |
|---|---|
| Stat boosts | Swords Dance, Growth, Belly Drum, Bulk Up, Agility, Focus Energy, Calm Mind, Cosmic Power |
| Recovery | Recover, Soft-Boiled, Morning Sun, Moonlight, Refresh, Rest, Wish, Recycle |
| Guards and counters | Protect, Detect, Counter, Mirror Coat, Barrier, Reflect, Light Screen, Safeguard |
| Stances and movement | Harden, Defense Curl, Amnesia, Meditate, Sharpen, Rage, Minimize, Teleport |
| Disruption | Leer, Glare, Scary Face, Mean Look, Foresight, Tickle, Yawn, Whirlwind |
| Status effects | Attract, Charm, Lovely Kiss, Sweet Kiss, Swagger, Sweet Scent, Smokescreen, Flash |
| Control and targeting | Block, Disable, Encore, Imprison, Lock-On, Mind Reader, Odor Sleuth, Psych Up |
| Other techniques | Camouflage, Double Team, Endure, Substitute, Pain Split, Perish Song, Curse, Splash |

**Combos and terrain**

- **Defense Curl** doubles Rollout’s opening power from 12 to 24 while the Defense boost is active. The other four rolls still use 24, 48, 96 and 192 power. Harden does not trigger this bonus.
- **Swords Dance** cuts exposed webs within 24 pixels when the dance finishes. **Growth** sprouts allied seeds and spreads allied plantings within 32 pixels. Each planting can spread once, through Growth or watering. If Snatch steals either move, the terrain effect follows the recipient.
- **Morning Sun** heals a quarter of max HP and thaws exposed ice within 24 pixels in any weather. **Refresh** clears exposed sludge within 12 pixels. Thaw ice first to uncover sludge beneath it. Walls and solid cover can shield terrain from these moves.
- **Splash** carries water from a puddle or open water to a 10-pixel radius around the landing. Use it to extinguish fire, clear sludge or water seeds. Dry ground, ice, mud and interrupted hops produce no spray.

Leech Life also has a new bite animation. Returning orbs mean the user recovered HP. A miss or a bite at full HP produces no orbs.

### Calling moves and countering attacks

| Move | Stamina | Cooldown | Field behavior |
|---|---:|---:|---|
| Assist | 23 | 3.5 s | Call a random eligible move from another party member’s equipped slots. Eggs, recursive calls, the engine’s forbidden moves and certain moves that need extra inputs or setup are excluded. With no eligible moves you keep your stamina and cooldown. |
| Bide | 20 | 6 s | Stand still for **2 seconds** without attacking or dodging. The HUD shows twice the direct HP lost so far. At the end, return that amount to the last attacker. Damage over time does not count. Switching cancels Bide. |
| Magic Coat | 16 | 4 s | For **5 seconds**, bounce the first eligible hostile status move back at its user. Damaging moves and their secondary effects pass through. A reflected move cannot bounce again. |
| Nature Power | 22 | 3 s | Call the move associated with the local terrain when you start casting. See the table below or open the move’s Details page. |

Assist and Nature Power use the caller’s stamina, cooldown and animation. Called streams fire a short burst. A called Hydro Pump or SolarBeam uses half charge.

| Terrain | Called move |
|---|---|
| Grass | Stun Spore |
| Long grass | Razor Leaf |
| Sand | Earthquake |
| Underwater | Hydro Pump |
| Open water | Surf |
| Pond | BubbleBeam |
| Mountain | Rock Slide |
| Cave | Shadow Ball |
| Other, including buildings and plains | Swift |

## Development launcher on macOS

Double-click [Play-Dev.command](../Play-Dev.command) in the project or copy it to the Desktop beside the `real-time-combat` folder. Choose a game in **Games**, click its cartridge, then choose **Continue**. Quit the dev game before launching another build.

Each launch builds the local `dev` branch into `build/dev/` and installs it in `~/Library/Application Support/LOVE/real-time-combat-dev/`. This profile has its own mods, imports, settings and saves. On `dev` the build includes your uncommitted changes. On another branch the launcher reads the latest local `dev` commit without switching branches. It works offline and never pulls from GitHub.

The first launch creates a save for each game without an existing save. Rebuilding preserves your progress. These are synthetic test saves with zero badges and the first Gym still open.

| Games | Starting location | Level 15 | Level 14 |
| --- | --- | --- | --- |
| FireRed, LeafGreen | Pewter Gym entrance, before Brock | Bulbasaur, Charmander, Squirtle | Pikachu, Butterfree |
| Ruby, Sapphire, Emerald | Rustboro Gym entrance, before Roxanne | Torchic, Mudkip, Treecko | Ralts, Taillow |

Each party has room for one catch. You have ₽15,000, 30 balls, healing items, six Rare Candies and an Old Rod. Use **Duplicate** in the launcher to keep a copy before playing. To add a fresh pre-Gym slot at any time, run `./Play-Dev.command --fresh sapphire` from the project. Substitute `firered`, `leafgreen`, `ruby` or `emerald` as needed. Add `--setup-only` to prepare the profile without opening the game.

For a new [development checkout](#build-and-verify-locally), use LÖVE 11.5 at `.local/love.app` and the pinned engine in `.local/engine-0.4.26` or `.local/engine`. Put your own ROMs in `.local/inputs/` as `firered.gba`, `leafgreen.gba`, `ruby.gba`, `sapphire.gba`, `emerald.gba` and `pmd.gba` (Red Rescue Team). The launcher also checks `ROMs/`, the project's parent directory and a sibling `kanto-rush/ROMs/` for named copies. First-time import and preparation can take several minutes. Later launches reuse those imports.

## Optional macOS practice profiles

These shortcuts are for a [configured development checkout](#build-and-verify-locally). Fresh practice saves skip story setup. Continue always loads your most recent save in that profile.

| Shortcut | Where to start |
| --- | --- |
| [Route 1 wild encounters](../Play-Real-Time-Combat.command) | Choose **Continue** and walk through grass. You have all three level 10 starters and ten Poké Balls. Try **3** for Ember. |
| [Route 8 doubles](../Play-Route-8-Doubles.command) | Choose **Continue**. Face the twins and advance the dialogue with **Z**. You control Charmander and Squirtle fights alongside you. Try **E** to change targets and hold **3** for Flamethrower. |

The table describes the starting practice saves. If you saved in Oak’s lab, finish the recap and choose a starter. The rival battle starts as you head for the exit.

The shortcuts use separate LÖVE profiles named `real-time-combat-firered-demo` and `real-time-combat-firered-doubles`. Their saves, settings and installed mods are separate from each other and from Kanto Rush. To repeat the twins battle, quit without saving and choose Continue again. An older save may log a mod version warning on first load. The verifier creates separate temporary profiles and refuses to overwrite existing practice saves.

## Advancing a battle

Use **Z**, **Space** or gamepad **A** to advance field battle messages. Advance the encounter message to send out your lead. In doubles, your second Pokémon follows. Combat waits for the cries, send-outs and tutorials. The first Kanto rival battle and the Birch rescue teach movement, lock-on, button assignments and stamina. The first group encounter explains how to change targets. Its completion flag belongs to this save.

Battles keep your usual map scale. The view stays still until your fighter moves outside the central area. Locking on or changing targets leaves the view in place. In multi-opponent fights, check the portrait panels for HP. When combat ends, the camera pans back to Red over 0.8 seconds before you regain control.

A knockout freezes the simulation and shows the impact at 40% speed. Advance the faint, EXP and level messages. On leveling up, the first stats page shows gains and the second shows totals. You may need to choose a new move or a replacement fighter before combat resumes. Multiple knockouts are presented one at a time. The mod shows the opposing trainer's defeat speech and actual payout before returning to FireRed's story script. Native story flags and follow-up conversations stay with FireRed.

### Choosing a replacement

When your lead faints and you have a healthy reserve, the party screen opens. Combat stays paused until you choose **Send Out** and advance the new fighter’s message. You must choose even if only one reserve is available. Eggs, fainted Pokémon and a doubles partner already fighting cannot take the slot. If only the active partner survives, you take control of it.

* Select **Summary** and move right twice to the Moves tab. Up and down select a move. **Z** or gamepad **A** opens its details, including stamina cost and cooldown. Press **X** or gamepad **B** to go back.
* From the party list or Summary, **M** or **LB** opens Known Moves directly. Use **Q/E** or **LB/RB** to compare teammates. Move assignments and Battle Options stay locked during replacement.
* A knockout clears lingering attacks. If the fight has moved far from the trainer, the mod looks for a reachable replacement position near the remaining opponent. A voluntary switch keeps the live attacks.

### Battle music

FireRed picks the battle theme. Combat sounds temporarily lower the music, including when an attack has a sustained sound. A successful throw leaves space for the catch cue. When more opponents remain after a catch, an evolution or a cancelled evolution, the battle theme continues from the same spot. FireRed handles the return to area music when the fight ends.

### Evolution during combat

A level gained after a knockout can trigger evolution. If an opponent remains, the scene plays after the EXP, stat and move pages, before the next send-out or the return to live play. On a final knockout, the scene waits until the closing dialogue ends and the trainers return to their places. FireRed checks eligibility, including Everstone, and plays the evolution scene. Press **X** or gamepad **B** during the alternating silhouettes to stop it. Cancelling consumes that level’s opportunity. A later level can trigger another check.

The new form keeps the amount of stamina spent and the cooldown time left on each retained technique. The field updates the sprite, size, stats, movement speed, passive and available moves for that individual. You can assign a new technique immediately or leave it in Known Moves. A field evolution skips the duplicate PP lesson. Level-up PP prompts and evolutions outside field combat still follow FireRed rules.

### Catching on the field

Use **Z** or gamepad **A** to advance the result after the fanfare. The Master Ball prompt starts on **No**. After a successful throw, the game returns to the trainer for the catch screens. If opponents remain, the camera pans back to your fighter after the catch screens. First catches get a Pokédex entry, followed by a nickname choice. When the party is full, the catch goes to the PC after naming. The PC transfer appears once. A failed throw leaves you on the battlefield.

In a wild group you regain control of your fighter if opponents remain. The combat clock stays stopped through the throw, menus and return. Only defeated opponents give EXP. If you caught the last Pokémon, the game resumes exploration directly from the capture screens.

## Battlefields

With [Papermon](mod-compatibility.md#papermon-3d-battles), **Automatic** and **Always arenas** can render the eight Kanto Gym Leader courts and generated arenas in 3D or HGSS. Try Misty’s pool, Surge’s conductive plates or a fishing encounter on the docks. Choose **Overworld only** to keep a battle in the original gym or League room.

On the field, open **M → O → Battlefield** or **LB → Y → Battlefield**. Use Left or Right to change the setting, then save on the field.

| Setting | Where you fight |
| --- | --- |
| **Automatic** (default) | The overworld when there is enough space, a matching arena in cramped areas, and a dedicated court for each Gym Leader. |
| **Always arenas** | A temporary arena for each supported encounter, including the same Gym Leader courts. |
| **Overworld only** | The engine takes over if the mod cannot find safe positions on the map. |

The catching lesson keeps its scripted positions. The setting leaves native battles, story progression, wild encounter tables and trainer parties alone.

On the overworld, the mod checks a walkable path from your trainer to each send-out and from your lead to each wild Pokémon. A clear tile behind a fence is only eligible if there’s a path to it. The checks include each fighter’s size, map collisions and occupied tiles.

Automatic mode keeps a battle in the overworld when the opening scores at least **70 out of 100** and passes the movement checks. Each fighter needs room to dodge in at least three directions and a clear attack lane. The game also checks for alternate paths and enough starting separation. Doubles and wild groups need more open ground.

For regular trainer battles and wild encounters while walking or surfing, Automatic tries one nearby formation if the first fails those checks. Each fighter can shift up to three tiles from its original starting spot. Trainers stay put during the retry, and the same path and movement checks still apply. If the retry fails, the battle uses an arena. Fishing casts and scripted landings keep their original placement rules.

All temporary arenas and Gym courts use a **24 × 18 tile** field, including doubles and rematches. A brief fade brings you into the arena. Catching a member of a group returns you to the same fight, including surface effects and damaged cover. The player and map objects stay in their original locations.

The 14 themes are grassy routes, forests, caves, mountains, beaches, ocean, docks, towns, interiors, industrial sites, deserts, volcanic ground, underwater areas and ruins. Terrain and cover vary with the encounter. Water affects movement and conducts electricity, grass interacts with fire, and terrain moves read the ground under the fighter. Solid obstacles stop attacks. Free-standing breakable rocks and hedges can be destroyed.

Forests have denser grass than routes, with trees and stumps along the path. On mountains, use the stairways to cross the cliffs between terraces. Underwater, the dark trench counts as water and the violet shelves provide solid footing. City plazas leave the entire interior open.

### Gym Leader courts

Leader layouts are fixed so you can learn their routes. Both teams can use the terrain. The floor flashes and sparks for a second before a timed effect activates. Step clear of the flash. Small glints mark Sabrina’s warp points.

| Kanto | Terrain | Hoenn | Terrain |
| --- | --- | --- | --- |
| Brock | Stone ring with breakable boulders | Roxanne | Stone exhibits with staggered cover |
| Misty | Pool divided by dry walkways | Brawly | Sandy ring bordered by water |
| Lt. Surge | Conductive strips and stamina shocks | Wattson | Faster alternating electrical pulses |
| Erika | Ignitable grass and breakable hedges | Flannery | Hot springs with steam bursts that push fighters |
| Koga | Poison vents leave sludge that water can clear | Norman | Open dojo with room to dodge |
| Sabrina | Paired pads teleport an idle fighter to a clear exit | Winona | Crosswinds reverse every four seconds |
| Blaine | Erupting vents damage nearby fighters | Tate & Liza | Alternating pairs of temporary, breakable barriers |
| Giovanni | Breakable rocks and sand deposits | Wallace / Juan | Wallace has a central pool in Ruby and Sapphire. Juan has reversing currents in Emerald. |

Emerald Gym rematches keep their leader’s court. The Champion battle against Wallace and Giovanni’s earlier story encounters use the normal field selection rules.

## Battle options and stamina

The bottom-right panel shows the selected item and quantity. Ruby and Sapphire use native bag icons prepared locally when you open Emerald, FireRed or LeafGreen with RTC. With Ruby or Sapphire alone, RTC uses the game's ball and berry art and draws simple symbols for other items.

Press **M → O** on the keyboard or **LB → Y** on a controller to open Battle Options. The choices live in the current save. Save the game on the field to keep them.

* **Use item** switches between a press and a half-second hold. The hold runs in real time. Releasing early or changing selection cancels it.
* **Battlefield** chooses the [arena setting](#battlefields).
* **Trainer pairs** chooses the doubles format below.
* **Controls** has Battle, Team and Aim pages. Use Left and Right to change pages. Confirm an action, then press the new key or button. Confirm a swap if another action uses that input. Esc cancels capture. Reset all clears combat overrides for this save. The engine still owns overworld and menu bindings.

Open **Known Moves** with **M** or **LB** from Summary or the field. The bottom right of the move list shows **Max STA** and the amount recovered per second while active. Base HP sets starting capacity between 90 and 115. Base Speed sets recovery between 13 and 15. Wild levels above level one earn 0.75 stamina each, rounded once. Each trained level earns one point. Trainer opponents receive full training credit. A level gained between rounds preserves the amount already spent. The bench recovers eight per combat second. Spending stamina normally delays recovery for a second, and numbness halves it.

Movement speed in battle depends on the species’ base Speed and the individual Pokémon’s Speed stat. The Thunder Badge adds 10% to the player’s team. The Speed value on the Skills tab is the underlying stat.

## Known Moves and doubles

Open a party member’s **Summary** and move right twice. The [Moves tab](../field_rush/summary_tab.lua) shows your four combat buttons first, followed by other known techniques. Scroll with Up and Down. Press **Z** or gamepad **A** for **Assign to Slot** or **View Details**. You can also use **1–4** to assign a move directly. Moving a technique leaves its previous slot empty. From the list, Left returns to Skills. In Ruby, Sapphire and Emerald, Right opens the native Contest Moves tab.

Press **M** or **LB** on the field, even while moving, or from Summary to open the same move list with Battle Options and party shortcuts. Use **Q/E** or **LB/RB** to change party members. In this menu, Left keeps the list open and Right opens details. From the details view, use Left or Right to compare techniques. **X** or gamepad **B** backs out one level. **Start** closes the shortcut menu directly.

The Move Deleter in Fuchsia City and the Move Reminder on Two Island have retired. Their conversations no longer open the party menu, erase an HM or charge mushrooms. This also removes their native PP services while Real Time Combat is enabled. Open **M** or **LB** in the field or Summary to rearrange known techniques for free.

The [move editor](../field_rush/book.lua) keeps the native party's moves and PP separate from field assignments. Until you assign a slot it uses supported native moves, falling back to the field learnset when necessary. The list includes Kanto Rush level-up techniques and supported native moves observed by the mod. Saved assignments and learned move history live under `session.modData.field_rush` and follow the individual across party slots. Use the normal save command to persist changes.

When a battle unlocks a field technique, use the arrows to choose a button and confirm with **Z** or gamepad **A**. Choose **Keep for later** or press **X** or gamepad **B** to leave the technique in Known Moves. Assignments take effect before the next opponent. The separate **Replace a move that uses PP?** prompt changes a native slot when all four are occupied. The mod listens for native teaching events, including machine and tutor moves, and remembers supported ones even if another move replaces them. Evolution carries known moves into the new form when the combat library supports them.

Use **Trainer pairs** in Battle Options or press **P** in Known Moves to change the format for your next double battle. The default **2 vs 2** keeps an AI partner. **1 vs 2** puts one player-controlled fighter against both enemies, as in Kanto Rush's field pairs. FireRed's script still checks for two usable party members before a double battle. Both formats use the normal trainer payout. If there are separate opposing trainers, each can send out only their own reserves and awards their own prize.

Each member of a pair throws and recalls from their own position. The Route 8 twins and Route 16 couple keep the same roster order whichever trainer starts the conversation. A VS Seeker rematch finds the same two trainers and keeps their upgraded team. A Trainer Tower double uses the two opponents on the floor. When two separate trainer records are present, the introductions, reserves, items and defeat dialogue follow those owners. The final cash page shows the combined award.

## TMs, HMs and tutors

The TM Case previews **STA** for stamina, **CD** for cooldown in seconds and **REACH** in pixels. Channeled attacks can show a cost per pulse. Teaching and assigning are separate. After a successful lesson, accept the assignment prompt to choose a combat button or decline to keep the move in Known Moves. You can reassign it later with **M** or **LB**.

| Source | Rule |
| --- | --- |
| TM | A successful new lesson consumes one copy by default. RTC respects reusable TMs in [QoL Suite and QoL Comp](mod-compatibility.md#which-qol). A duplicate, incompatible recipient or missing item leaves the Bag unchanged. Reassigning a known move is free. |
| HM | The item is reusable. A supported HM such as Cut remains available on the map even if the Pokémon has four other native moves and four other combat buttons. Badge and story checks still apply. |
| Tutor | A compatible lesson unlocks the move permanently for that individual. The 15 ordinary tutors use FireRed's one-time scripts. At Cape Brink, lead with a Venusaur, Charizard or Blastoise at 255 friendship for Frenzy Plant, Blast Burn or Hydro Cannon. Each has a separate reward flag. |
| Rare Candy | New techniques are offered after stat growth. Native level-up and evolution prompts can follow. |
| Scripted move | A script that replaces a native move preserves supported old and new moves in Known Moves. When a mod supplies an alternate starter in Oak's lab, the starter rule can provide an initial damaging technique. Real Time Combat leaves starter selection to FireRed and other mods. |

Supported machine and tutor lessons fill a spare native slot if available. A full native moveset stays intact. FireRed handles HMs and tutors outside the field library. A TM without a supported field technique is declined. Field-only moves require Real Time Combat to be enabled.

### Which TMs work?

The [compatibility check](../tests/field_teaching.lua) compares the first 251 species in the generated Kanto Rush 0.34.0 library with this package. Both support the same 4,936 of 5,183 FireRed TM pairings, all 604 HM pairings and all 1,549 tutor pairings including Cape Brink. A pairing means one eligible species and one teaching method. The comparison checks move keys. The gameplay tests use selected recipients.

Both libraries lack a field recipe for these FireRed TM combinations.

| TM | Affected recipients |
| --- | --- |
| TM10 Hidden Power | All 242 eligible species in this group |
| TM11 Sunny Day | Porygon |
| TM18 Rain Dance | Porygon and Girafarig |
| TM27 Return | Lugia |
| TM32 Double Team | Spinarak |

## Field controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Advance a battle message | Z or Space | A |
| Move | WASD or arrows | Left stick |
| Aim independently | IJKL | Right stick |
| Toggle lock / cycle target | Q / E | Right stick click / B |
| Move slots 1–4 | 1, 2, 3, 4 | LB, RB, LT, RT |
| Dodge or backstep | Space | A |
| Select reserve / switch | [ or ] / Tab | D-pad left or right / Y |
| Select item / use | Z or C / X | D-pad up or down / X |
| Pause | P or Esc | Start |
| Flee a wild encounter | Hold R for one second | Hold Back for one second |

When a locked opponent faints, the lock advances to the next available foe in **E** or **B** order. If you turn lock-on off with **Q** or a right stick click, you stay in free aim.

Selecting an item or teammate pauses combat. Press the use or switch button to confirm, or move to resume. **P**, **Esc** or gamepad **Start** pauses separately. You can still change the selection and use an item or switch while paused. Wait for an attack, stagger or dodge recovery to finish before switching.

The native Start key also opens the legacy action list. Inside that menu use the arrows to browse, Z to choose and X to go back. Native dialogue still uses Z to advance. The verifier sends simulated gamepad actions through the engine. A physical controller has yet to be tested.

## What the mod owns

[The battle adapter](../field_rush/battle_adapter.lua) uses the generated Kanto Rush simulation and move data, including stamina, cooldowns, collisions, timed conditions, type passives, held items and projectile interactions. It advances combat at 120 steps per simulated second. Attacking leaves native PP intact. FireRed supplies the encounter tables, map layouts, travel rules and shiny odds. FireRed determines when ordinary wild battles start. The mod rolls for extra opponents only after a step encounter begins.

* [Field scrolling](../field_rush/camera.lua) uses FireRed’s viewport size and camera offset. The mod leaves the renderer’s world canvas, scale and callbacks alone. Visibility, positional sound and effects use the same field bounds.
* [Move art](../field_rush/move_art.lua) wires the same procedural effects into the field renderer and contact feedback. The number of species and move combinations depends on the active game’s teaching tables. The private damage calculator reads the authored physical and special categories, live badges and held equipment without changing FireRed's turn-based formula.
* [Overworld combat](../field_rush/arena.lua) uses Kanto Rush's connected outdoor region. It loads collision, ledges, water and blocking NPCs as fighters approach each map. The native renderer draws combatants in its normal elevation and foreground passes. Trainers can step apart without moving the story's underlying event objects. The camera and trainers return when the battle ends.
* [Arena selection](../field_rush/arena_stage.lua) applies the [same playability checks](../field_rush/arena_space.lua) to the field and to each [generated layout](../field_rush/arena_layout.lua). The generator uses its own random stream and tries a clear floor if four variants fail. [Arena rendering](../field_rush/arena_scene.lua) replaces only the field plane during the fight.
* Water, grass and collision geometry come from the active battlefield. Ledges come from live maps. The simulation owns temporary surfaces, projectiles and breakable cover. A switch retains the battlefield and allows stamina recovery on the bench. The encounter's terrain changes expire at battle end.
* [Encounter openings](../field_rush/entrance.lua) keep the fishing arc, group cries, Tower reveal and tutorial pages. Your lead, doubles partner and opposing trainers use the same [beam, flash and cry](../combat/transfer.lua) as a switch. A two-trainer encounter retains both owners.
* [Presentation](../field_rush/draw.lua) uses the original field actor and effects renderer, portrait panels, status cards, animated meters, move wheel and selectors. The wheel shows the bound keys or controller buttons directly beside the move names. [Sound](../field_rush/sound.lua) uses the combat voice pool and imported sound recipes. The field mix follows the current FireRed music setting, including cry ducking and fades.
* [Opponent logic](../field_rush/opponent.lua) uses Kanto Rush's tactical decisions and classic fallback. The ally and foes target hostile fighters. Each AI starts observing on its first simulation tick. The original reaction delay still applies. New fighters start with fresh observations. Stamina recovery and item checks run before decisions, then terrain steering runs before switches. A single trainer's two fighters share item stock. Paired trainers have separate inventories. Tactical bosses can recall a fighter for a better matchup and hold the ace for last. The highlighted enemy owns the opponent portrait. A fainted lead uses the [replacement flow](#choosing-a-replacement).
* FireRed's helpers calculate EXP, teach moves, evolve party members, roll catches, store captures and award prizes. Advance a throw's result with **Z** or **A**. The mod confirms Master Ball use and runs Kanto Rush's ball throw, shakes, Pokédex registration and nickname flow. Choosing No keeps the species name. A full party sends the catch to the PC. The original completion callback applies trainer progress, resumes scripts and handles whiteouts or special losses.

## Special encounters

### Wild groups, fishing and trainers

* Walking or surfing can put you against two or three wild opponents. At or below the area's highest level, the initial chances are 12% and 3%. They rise with your lead's level up to 30% and 10%. Repel and combat support can reduce the group. Press **E** or **B** to cycle the target before throwing. Catching one lets you keep fighting the others. Only knockouts earn EXP.
* A successful rod encounter starts with a leap from the water into a reachable landing spot. If the shore is too crowded, Automatic uses a dock arena. Your lead enters after the landing and encounter message.
* The mod uses the authored field kits for 32 boss lineups, including rival variants, Gyms, the League and rematches. It checks the incoming roster before applying additions. Original trainer records, prizes and story completion stay with FireRed.
* A Rocket grunt with reserves can call for backup after three seconds if a teammate fainted or the active enemy team is at most half healthy and you have at least a ten percentage point health advantage. Calls are at least eight seconds apart. Up to three enemies can be active.
* In the Old Man's catching lesson, advance with **Z**, select with **Z/C**, throw with **X** and confirm after the fanfare. The demonstration leaves the party and Bag alone.
* Trainer Tower battles use the supplied team and skip ordinary EXP and prizes. The original script receives the result. In Pokémon Tower an unidentified ghost blocks attacks. Use the Silph Scope for the reveal. The ghost cannot be caught.

## How the handoff works

The mod requests `engine_internals`. [main.lua](../field_rush/main.lua) wraps the Gen 3 battle bridge in memory and temporarily intercepts `Battle.start` during a supported synchronous start. This retains the native party view and result callback. The temporary function is restored immediately. The mod pushes a battle screen, then pops it and reports `win`, `lose`, `catch` or `run` once. The engine checkout remains unmodified.

Weak references identify walking and fishing encounters without modifying the returned encounter records.

[Encounter staging](../field_rush/staging.lua) checks script and map IDs, the original trainer before a VS Seeker rematch, and Trainer Tower floor assignments. League rooms use the fighting floor as the center of the retreat. If a trainer is absent, the mod can draw a temporary trainer from an unambiguous matching map event or Tower entry. The sprite exists only for this fight. It never enters the map’s NPC list. A stationary wild encounter hides its own object while the fighter uses a reachable landing near it.

[Music](../field_rush/music.lua) pauses FireRed’s live playback queue and uses the stock synchronous player for the intervening scene. It returns the same queue and worker to FireRed on resume or teardown. No song data is saved or added to the mod. [Known Moves](../field_rush/book.lua) temporarily supplies a read-only Moves tab during mandatory replacement. Both integrations rely on private v0.4.21 behavior.

[Teaching](../field_rush/training.lua) adapts the generated machine rules to the native item, party, field-move and script paths. The script still checks tutor availability and records the result. The adapter uses temporary views for party actions, HM queries and the TM Case. A field assignment never appends extra native move slots to a save.

[Evolution](../field_rush/evolve.lua) runs FireRed’s native scene against the bridge party. During that scene the mod temporarily filters the native learn queue for just the evolving party member. It restores the previous function when the scene finishes, is cancelled or the battle closes. The standalone [combat modules](../combat/) include the retirement scripts and the capture and return sequences.

The adapter depends on private functions and the bridge's pending completion state. A different engine revision, a mod that defers battle startup or another wrapper on the same functions could change the result. The mod blocks saving during field combat. Runtime recovery attempts a native battle with surviving enemies. It cannot undo an inventory or reward operation already performed.

### Type passives

A temporary record supplies species, personality and both original trainer ID halves to Kanto Rush's resolver. The default is deterministic and consumes no gameplay RNG. The temporary battler's native ability is set to zero while the Pokémon's saved ability remains intact. Native battles retain that original ability. The Skills page draws a temporary copy with the field passive and its description.

Explicit choices live in `session.modData.field_rush.passives`. Their keys combine trainer ID, secret ID, personality and species. Party order does not matter. An evolved form gets its own roll, and exact clones share an override. The mod exports `passiveFor(mon)` and `setPassive(mon, id)` after the adapter initializes. The setter validates species eligibility outside combat. The Ability Capsule uses FireRed's item-effect API and costs 2,000 at the vitamin clerk on Celadon Department Store 5F. Use it on a party member outside combat to reroll a different passive. The mod aliases the X Special icon when drawing item 500.

## Verification and limits

The [driver](../tests/field.lua) uses isolated profiles. These checks cover different parts of the integration.

| Check | What it exercises |
| --- | --- |
| Field regressions | Run `regression` to open Known Moves during movement, check paths at the Route 1 fence or in Petalburg Woods, and play the Hoenn rescue from the bag through a forced knockout and the return to the lab. Ruby and Sapphire also capture both Summary cursor colors. |
| Arenas | Run `arenas` on each game for menu settings, selection, terrain, leader entrances, court effects and cleanup. FireRed also has `auto-legend`, `arena-fish`, `arena-pack` and `arena-double` for Seafoam, fishing, mid-pack capture and paired trainers. |
| Battlefield survey | Opt in with `--cases arena-survey` on any game. The [survey](../tests/arena_survey.lua) writes `<game>-openings.csv` to the test output folder. Compare the means of `old_field` (73), `cutoff_only` (70) and `field` (70 with a nearby retry) for overworld shares. Blank scores mean a check failed before scoring. The sample covers one approach per available sight trainer per map and up to six wild tiles per map per terrain. It measures map coverage and does not weight encounters by time spent in each location. |
| Field view and stamina | Check fixed scale, steady field position and unchanged renderer callbacks as a target moves away, returns and faints. Verify the slow-motion clock and frozen simulation. Verify capacity, delay and active regeneration. |
| Controls and dialogue | Check a trainer tip and Brock's TM text. Load an old camera preference, enable item holds, capture a new move key and use it in a real encounter. Advance trainer send-outs, defeat speech and payout. |
| Upgraded moves | Cast all 64 moves in a live battle, check audio profiles and draw windup and release frames. Check Snatch, terrain behind cover, delayed healing, guard triggers, Rollout power, Splash landings and Leech Life. |
| Move feedback | Stage Metal Claw, Dragon Claw, Mega Punch and Rock Slide on Charmander. Trigger each through the input hook and check cast acceptance, stamina cost and the HUD feed. |
| Native control and wild encounters | Walk through Route 1 grass with and without the ZIP, fight, flee, switch, lose, learn Ember, evolve, catch to the party or PC. The storage tests use Master Balls. |
| New field cases | Seed two- and three-member groups on Route 1. Catch before and after a knockout and check EXP and party writeback. Trigger a rod encounter at a Pallet shoreline and check the frozen clock, landing and return. |
| Safari visit | Enter with the engine’s Safari helper, check that a step reduces the budget, and confirm a wild encounter starts the native Safari battle. |
| Boss and team decisions | Give Brock’s lead a short Perish Song countdown with attacks on cooldown. Verify the AI chooses a legal switch, preserves the ace and completes the script. In a paired encounter, put the ally to sleep, injure both enemies and give one trainer a Potion. Verify the decision freezes while paused and heals the correct fighter afterward. Stage Lorelei at the bridge and check her six-member lineup. Lower a grunt's HP in the Rocket Hideout and wait for backup. These tests force knockouts. |
| Machines | Use the TM Case on a full moveset, check single-use and duplicate handling, reject an incompatible recipient and verify reusable Cut via the party menu, field lookup and script command. Save and restart to check HM access and the assigned TM. Also check an HM with a spare slot. |
| Scripted grants | Invoke all 15 ordinary tutor specials on selected compatible species, then all three Cape Brink lessons at friendship 254 and 255. Check each claimed flag. Exercise a scripted move replacement, an alternate starter and a Rare Candy. These fixtures enter through commands and handlers and skip the surrounding NPC quests. |
| Choreography | Check lead and ally send-outs, recalls, switches, rival tutorial, group prompts, fishing and ghost reveal. Hold simulation time fixed during introductions and KO sequences. Exercise fainting, stat pages, reserve deployment and simultaneous knockouts. |
| Learning | Assign Ember to slot four on level-up. With four native moves, decline the field assignment and replace Toxic in FireRed. Verify Toxic stays equipped in combat. Teach and replace Flamethrower through native helpers and recover it in Known Moves. |
| Real trainer scripts | Talk to a Viridian Forest trainer and Route 8's twins. Check EXP, money, defeated flags and field unlock. Check automatic lock-on after a knockout and confirm that a manual unlock persists. Compare wild and trainer EXP with the engine’s calculation. |
| Scrolling | Position a fighter near Route 1's northern boundary, walk across it, verify camera displacement and an unchanged player location, then place the fighter in Cerulean to check distant map loading and fighter visibility. Flee and verify that the camera passes the midpoint and lands on Red while combat stays paused. |
| Terrain | Use a simulated right trigger to fire Water Gun and check for wet ground. Separately, apply water and heat directly to real grass cells in the running simulation. Check steam, ignition, preservation through a switch, dousing, freezing and melting. |
| Scripted cases | Stage the native battle bridge arguments for an early rival loss, Snorlax, Articuno, the Tower ghost with and without the Silph Scope and a roaming beast. Verify the return and relevant save state. These fixtures skip the surrounding quests. |
| Passives | Choose a different passive, set Cinder Step and assign Ember to slot 2. Save, restart, reload and verify the slot and dodge trail. |
| Interfaces | Check Celadon shop stock, exercise the capsule effect, open the Skills and Known Moves screens, change the active party member, inspect a move and reassign Ember. Exercise the new key in combat and verify native PP and ability preservation. |
| Capture | Check the transition order, battle suspension, first registration, declining a name, naming with a full party, deferred PC delivery and the return to surviving opponents. |
| Evolution | Enter a Forest trainer fight one EXP short of level 16. Check both evolution and cancellation, stamina spent, cooldowns, new passive, next send-out and the committed form. Evolve Caterpie on a final knockout, assign Harden and check the field and PP slots separately. |
| Retired NPCs | Talk to both NPCs in their houses, check the dialogue, money, moves and PP, then open Known Moves after control returns. |
| Trainer ownership | Talk to the second trainer on Routes 8 and 16. Check the owner of each throw and recall in one-on-two and two-on-two battles. Stage the Route 8 rematch, a Trainer Tower double and two Forest trainers with independent teams, reserves, defeat lines and prizes. |
| Replacement | Reject a fainted fighter and an active doubles partner. Check the single-reserve prompt, Summary tab, shortcut, detail screen, locked assignments, frozen clock and return to the fight. |
| Playback | Check lower volume during a throw, the catch theme, the same battle source and worker after capture or evolution, and map music after the last catch. A separate Lua test simulates focus changes, volume changes, shutdown and an unavailable native player. |
| Scripted staging | Use the native League room and a script-only Lorelei battle, single and double Trainer Tower battles, an absent pair, Route 12 Snorlax and Seafoam Articuno. Check owner-specific throws, native object identity and reachable wild spawns. |
| Additional fixtures | Test the catching tutorial, a generated Trainer Tower floor, two opposing trainers with reserves, one-on-two combat and a forced switch. The driver sets HP to zero for targeted KO checks. |

### Remaining gaps

* Link battles, external partner battles, Poké Dude demonstrations and unsupported battle types stay native. Unsupported parties or maps without room can fall back too.
* FireRed owns quest progression, native prizes and the fishing bite sequence. Selected NPC lines, tips, badge explanations and PP prompts match the field rules. The mod excludes conversion-specific dialogue about flight, party-wide EXP sharing, altered trade evolutions and randomized teams.
* FireRed controls the outer story timing, Pokédex registration, naming and evolution scenes. A fight with no reliable sprite match can use a roster announcement without a visible thrower. Kanto Rush’s custom map layouts and story edits are outside this mod.
* In FireRed and LeafGreen, press **F7** in Papermon 1.15.2 to choose **3D** or **HGSS** while exploring. Both modes work across Kanto and the Sevii Islands. Hoenn battles use the flat view. In Rock Tunnel, use Flash to see opponents outside your circle of light. See [mod compatibility](mod-compatibility.md) for the renderer limits, special encounter rules and menu workarounds.
* Playback continuity depends on FireRed’s native music source. An alternate soundtrack without a compatible player can restart the track. Other mods that replace the audio player or Summary screen could conflict with these temporary changes.
* The map graph comes from stock connections. The tests cover a small sample of routes, interiors, elevations and scripted trainer positions. The original trainer remains on the encounter map even if combat scrolls far away.
* The mod cannot reconstruct old moves already deleted before installation. Turn-based ball bonuses use elapsed combat time. The AI tests cover specific decisions and do not establish equivalent difficulty across matchups.
* The tests cover selected interactions. Wild and trainer victories passed with the stock Mew Starter example enabled. Full quest playthroughs, physical gamepads, a real shop purchase, all move combinations and other mod pairings still need playtesting. Item ID 500 and the wrapped functions can conflict with other mods.

## Build and verify locally

Python 3.11 or newer and Git are sufficient to package the mod. The pinned checkout supplies the stock opponent constructor. The packer verifies its revision and a clean working tree. It reads no private game files.

```sh
git clone --depth 1 --branch v0.4.26 https://github.com/bryanthaboi/gen1recomp.git .local/engine
python3 pack_field.py
python3 tests/field_package.py --luajit luajit
```

Install LuaJIT for the full package audit. The audit runs the engine’s strict Modkit validation, lint and strict Gen 3 check on the unpacked ZIP. Omit `--luajit luajit` for a Python-only archive check.

The integration driver uses macOS LÖVE profiles. Place LÖVE 11.5 at `.local/love.app` or pass `--love` with the executable path. By default the verifier runs the FireRed suite. It imports FireRed, checks the missing-ROM prompt, rejects a modified ROM, imports Red Rescue Team and reinstalls the ZIP to test preservation. It interrupts and resumes preparation, checks selective repair and cache reuse, then starts a separate process per case. Logs and screenshots go to `build/field/` unless you set `--out`. A reload case runs its prerequisite save first.

```sh
python3 verify_field.py --game ruby --rom "/path/to/Ruby.gba" --rescue-team "/path/to/Red Rescue Team.gba" --cases gen3 regression arenas upgraded
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --cases gen3 regression arenas upgraded control win trainer camera
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --with-mew --cases win trainer
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --keep-going
```

To test an update, supply a previous RTC ZIP and a companion ZIP. The FireRed check saves an Ember assignment and Cinder Step passive, enables the companion, replaces RTC and continues the save. It checks the imported file, enabled mods and warm cache without reimporting. The legacy 0.9.0 path also requires `--reference`.

```sh
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --upgrade-from "/path/to/real-time-combat-1.0.1.zip" --with-mod "/path/to/papermon-1.15.2.zip" --cases win trainer compatibility
```

To check first-use delays, add `--cases party_perf paper_perf` to a FireRed run on an idle machine. The [party driver](../tests/party_perf.lua) measures opening the party and selecting the lead twice. The [battle driver](../tests/paper_perf.lua) starts a fresh process so the party test cannot warm up combat. Run once with RTC alone and again with Papermon. See the [timing notes](mod-compatibility.md#reproduce-the-checks).

For the practice shortcuts, create each profile once. Rebuilding a ZIP leaves an installed copy unchanged. Do not remove an existing practice profile without backing up its saves.

```sh
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --demo
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --doubles-demo
```

### Compare with Kanto Rush

The Python builder produces a private reference in the original v0.9.0 format. It is excluded from the player ZIP. Rebuild the reference with the current move rules before comparing a release. Older files can contain obsolete descriptions, effects and combat values. Install Pillow in a development environment and run the following checks. The comparison reads the private cache generated by the stock launcher. It compares decoded pixels because PNG encoders can produce different bytes for identical images.

```sh
python3 -m pip install -r data_builder/requirements.txt
python3 data_builder/build.py --firered "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --output build/combat.rtc
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --reference build/combat.rtc --cases win
```


To check an upgrade, add `--upgrade-from /path/to/field_rush-0.9.0.zip` to the command with `--reference`. The driver equips a move and a passive on 0.9.0, saves, replaces the mod, supplies Red Rescue Team and verifies the same assignment and passive after loading the save. Use `--with-mew` to also enable the engine's example starter mod.

The following checks run with LuaJIT from the project root. Extract the public ZIP into an empty directory. Use a FireRed test profile containing an imported game for the roster, teaching and audio checks. The optional reference is a trusted, locally generated Kanto Field Battles 0.34.0 library. It is needed only for comparison.

```sh
mod=build/check
profile="/path/to/FireRed-profile"
reference="/path/to/kanto-rush-dev/mods/kanto_field"
unzip -o build/real-time-combat-1.1.0.zip -d "$mod"
luajit tests/field_rules.lua "$mod" .local/engine build/combat.rtc
luajit tests/field_music.lua "$mod"
luajit tests/arena_layout.lua "$mod"
luajit tests/field_staging.lua "$mod" .local/engine
luajit tests/field_rosters.lua "$profile" "$mod" .local/engine build/combat.rtc
luajit tests/field_teaching.lua "$profile" .local/engine "$reference" "$mod" build/combat.rtc
luajit tests/field_parity.lua "$mod" .local/engine build/combat.rtc "$profile" "$reference"
python3 tests/field_package.py --data build/combat.rtc --assets "$reference"
```

The offline parity test compares the private reference against Kanto Rush for every body, effect, move, learnset, scale and audio profile. The package test verifies the file index, SHA-256 of every section and, with the reference present, the exact PNG bytes. A full story playthrough and physical controller testing remain separate tasks.
