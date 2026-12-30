# Playing Real Time Combat with other mods

**Real Time Combat 1.1.0** works on its own. To try 3D battles, install **Papermon HD-2D 1.15.2** alongside RTC, enable both for **FireRed** or **LeafGreen** and press **F7** on the field. The released Papermon ZIP works without an engine patch or the Battle Scenes add-on.

We tested the 1.1.0 ZIP on macOS with gen1recomp **v0.4.26** and Papermon **1.15.2**. FireRed and LeafGreen each passed 44 arena checks across 3D and HGSS and 706 casts in 3D. The earlier 412-map sweeps used **v0.4.24** and Papermon **1.14.2**. See [how to repeat the checks](#reproduce-the-checks) for coverage and limitations.

## What works and where to contribute

| Mod and versions | Behavior in 1.1.0 | Work remaining and likely upstream needs |
| --- | --- | --- |
| [Papermon HD-2D 1.14.1](https://github.com/Nexhas28/papermon/releases/tag/v1.14.1) through [1.14.2](https://github.com/Nexhas28/papermon/releases/tag/v1.14.2) and [1.15.0](https://github.com/Nexhas28/papermon/releases/tag/v1.15.0) through [1.15.2](https://github.com/Nexhas28/papermon/releases/tag/v1.15.2) | RTC can use [3D scenery across Kanto and the Sevii Islands](#papermon-3d-battles), including Surf, fishing, packs and scripted encounters. | No PR required. A small [optional depth accessor](#optional-papermon-change) would remove the dependency on renderer internals. |
| [Vivid Worlds 2.4.6](https://github.com/poooooby/wilds-of-hoenn/releases/tag/v2.4.6) | Ordinary visible encounters can use RTC. Herd leaders with support, wild doubles and Sweet Scent encounters stay turn-based. | No PR needed for ordinary encounters. Medium to high effort for special encounters. Ask for a supported way to read encounter details before implementing them. |
| [CapnJames95 QoL Suite 0.3.16](https://github.com/CapnJames95/gen1recomp-qol-suite/releases/tag/v0.3.16) | Field combat, Known Moves and the Reusable TMs setting work in FireRed. | Low effort for core support. Port any desired battle shortcuts or pacing changes individually in RTC. |
| [Theeohn QoL Comp 1.7.5](https://github.com/Theeohn/QoL-Comp/releases/tag/1.7.5) | Same checks passed with its own Keep TMs setting. | Low effort for core support. Features such as picking a lead during the native intro would need an RTC equivalent. |
| [WoobOS 1.5.6](https://github.com/poooooby/woob_os/releases/tag/v1.5.6) | Field shortcut, wild victory count and forced replacement work. Modern Summary misses the Known Moves shortcut. | Medium effort for full menu integration. A Summary action for other mods would be a useful WoobOS PR. |
| [SuperVoxel69 0.1.16](https://github.com/bryanthaboi/supervoxel69/releases/tag/v0.1.16) | Explore in voxels, fight in 2D, return to voxels. Let its map cache finish building first. | No PR needed for this mode. Native voxel battles are a large project. Try actor cards first, then identify missing rendering hooks. |

Use **one field renderer**. [Papermon declares a conflict with SuperVoxel69](https://github.com/Nexhas28/papermon/blob/v1.14.1/mods/papermon/manifest.json). Finish any first-run prompts before testing. Keep a backup of your save.

These FireRed combinations passed the encounter, replacement, renderer restoration and TM checks on gen1recomp **v0.4.26**.

| Renderer | Encounters | Menus | QoL |
| --- | --- | --- | --- |
| Papermon HD-2D 1.15.2 | Vivid Worlds | WoobOS | CapnJames95 QoL Suite |
| SuperVoxel69 | Vivid Worlds | WoobOS | Theeohn QoL Comp |

## Papermon 3D battles

Select **3D** or **HGSS** with **F7** while exploring. RTC recognizes Papermon **1.14.1–1.14.2** and **1.15.0–1.15.2**. The tests used 1.14.1, 1.14.2 and 1.15.2. Support for 1.15.0 and 1.15.1 is based on source review. Leave **Battlefield** on **Automatic** for normal play. Choose **M → O → Battlefield → Overworld only** to keep a fight in its original room, including leader and League battles. **Automatic** can choose a temporary arena when space is tight or a boss has a custom arena. Papermon Battle Scenes is a separate optional add-on for turn-based battles.

**HGSS** uses Papermon’s [orthographic field camera](https://github.com/Nexhas28/papermon/blob/v1.15.2/mods/papermon/camera.lua#L156-L165). It keeps the 3D lighting and shadows, so switching modes may have little effect on frame rate. Papermon’s [Battle Views](https://github.com/Nexhas28/papermon/blob/v1.15.2/mods/papermon/main.lua#L106-L135) only accept the perspective camera. RTC uses a 0.1° lens during HGSS fights. This preserves a small variation in sprite scale for depth testing while keeping distant fighters virtually the same size as nearby ones.

**Gen 3 Colors.** In gen1recomp 0.4.26, the grayscale setting recolors the field and fighters. RTC draws its health bars, portraits and move prompts in color over the scene.

**Temporary arenas** work in both modes. Use **Automatic** for the eight custom Kanto Gym Leader courts or **Always arenas** to try generated terrain in regular fights. RTC [maps each layout](../field_rush/papermon_arena.lua) onto tiles from the player's imported game. Papermon builds the scenery, water, lighting and shadows. RTC keeps its own collisions, breakable cover, court lines, conductive strips and timed hazards. Some scenery is an approximation. Industrial arenas use Vermilion Gym fixtures and ruins use Cerulean Cave stone. On fishing maps, dock obstacles look like cargo and open-water obstacles use gray reefs.

HGSS and temporary arenas use [a private rendering context](../field_rush/papermon_scene.lua) passed through Papermon’s world pipeline before the first battle view. Only the arena context sees a replacement map definition. The original map, player, scripts and selected pipeline level stay in place. This relies on Papermon retaining the last field context. RTC enables it only on reviewed versions. Check the context handoff in `main.lua`, the arena suite and the depth tests below before adding a new version.

**Camera performance.** Papermon [rebuilds streamed scenery](https://github.com/Nexhas28/papermon/blob/v1.15.2/mods/papermon/scenery.lua#L138-L141) when its tile coverage changes. RTC holds that coverage steady through a zoom. A wide battle can increase it in steps. RTC adjusts the lens and crops the resulting scenery and depth together. This can soften the zoomed background. Fighters, effects and the HUD keep their output resolution.

**All 412 stock field maps** in Kanto and the Sevii Islands can use the 3D camera. RTC checks the [game’s map catalog](../field_rush/compatibility.lua) and adjusts the angle for the terrain. This covers both halves of Route 21, forests, coasts, caves, towns, buildings, ships, all eight gyms, Rocket Hideout, Silph Co., the League, Trainer Tower and the event islands. Rooms without encounters stay quiet unless a script or another mod starts a fight. The five link rooms, four prototypes and four unused houses are outside this set.

* **Wild and scripted fights** include RTC packs, roamers, stationary legendaries and Pokémon Tower ghosts. Large flying opponents get extra headroom. On Navel Rock’s summit the lead lands on the open shelf below the narrow ridge so Ho-Oh’s wings leave it visible.
* **Rock Tunnel** keeps the field’s light circle in 3D. The camera follows your lead in darkness. Opponents and attacks outside the circle can disappear from view. Use Flash to see the whole fight.
* **Trainer battles** support singles, reserves and pairs with both trainers present. The **Route 8 twins** work with Automatic and both 2 vs 2 and 1 vs 2 settings. The Route 16 pair starts close enough to trigger an arena in our test. Select **Overworld only** to fight on the route itself.
* **Gym puzzles** keep their field collision. Cerulean distinguishes the pool from the walkway. Vermilion respects the switch gate and bins. Fighters cannot land on Saffron's active warp pads. In Fuchsia, touching an invisible wall briefly reveals that panel in both 2D and 3D.
* **Rocket reinforcements** can bring up to three opponents into combat together in eligible Rocket battles. The camera follows each throw and tightens once only one opponent remains. Spin arrows remain traversable during combat without triggering the field puzzle. RTC keeps landings off active warp pads, arrows in the Hideout, Rocket Warehouse and Viridian Gym, fragile ice and waterfalls. It respects the current Card Key door state. On Hideout B4F, Giovanni and the player walk around his desk to reach an open lane. This placement also applies to flat overworld battles.
* **Indoor camera** framing includes both trainers during the opening throws. In the narrow S.S. Anne cabins the camera moves closer when the fighters are near each other. You can still see dark space beyond the walls, and portraits can cover trainers once the camera follows the fighters.
* **Camera** framing includes both opposing trainers and all landing spots for the opening throws. It then follows the active fighters, widens as they spread out and tightens after recalls. At extreme distances the camera stays near your lead, so a distant fighter can leave the frame. Portraits fade when they cover a fighter.
* **Native encounters** retain their own rules. Paid Safari Zone visits keep the game's capture battle, balls and step counter. Link battles stay with the game.
* **2D combat** still applies to Hoenn, doubles without two known trainers and unsupported field maps. Papermon's Original view also uses 2D combat. If Papermon cannot supply its battle view, RTC continues the same fight on the flat field. Nothing changes the selected exploration renderer.
* **Fishing and surfing** use a steeper camera on supported maps. RTC keeps the rod animation and the surf mount. **Automatic** can still choose an arena in tight spaces. Water during a 3D fight uses Papermon's surface height. Over a quarter second, a fighter sinks until roughly a quarter of its idle sprite is below the ripples. The 2D view keeps its usual one-third depth. A raised dock in front can hide more of the sprite. Movement penalties are unchanged.
* **Breakable obstacles** use the fighters' pixel scale. RTC draws Rock Tomb, Rock Slide, Sheer Cold ice blocks and Frenzy Plant hedges at 16 pixels per tile before scaling them with the camera.
* **Scenery** can hide parts of fighters, trainers, projectiles, beams, grouped flames, waves, spray and ground effects. Trees can also interrupt the glow of send-outs and recalls or hide a thrown Poké Ball. Standing grass covers feet when enabled in Papermon. Behind dense cover, fighters have a translucent silhouette with a light outline. Labels, aim guides, attack indicators and the HUD stay readable.
* **Bystanders** stay visible on the starting route and on connected maps as fighters approach. RTC freezes native NPCs and field objects in their current poses when it loads each map’s collision. A person caught mid-step can still reserve both the starting tile and the destination. Bystanders don’t affect camera framing. Participating trainers use their battle animations.
* **Visual limits.** Papermon supplies the lit 3D map without people or field weather. RTC adds native sprites, combatants, visible followers and custom upright sprites supplied through the field actor list. A mod that draws directly to its own screen or uses a separate renderer can still be missing. RTC approximates a plume with a continuous sheet of fire. Where several flames overlap, their heights blend together. Scenery can still hide parts of the fire.

Papermon's [field effect callback](https://github.com/Nexhas28/papermon/blob/v1.14.1/mods/papermon/actors.lua#L624-L652) has a 16×16 limit. RTC instead uses the public [Battle Views API](https://github.com/Nexhas28/papermon/blob/v1.14.1/docs/Battle%20Views.md). The [RTC renderer](../field_rush/papermon.lua) asks Papermon to draw the map, projects each sprite at its feet and maps ground effects onto a mesh sampled from the same terrain. This avoids the atlas limit for fighters, projectiles and attacks. It keeps the original combat simulation, field coordinates and HUD.

### How scenery occlusion works

Papermon already renders a [readable depth texture](https://github.com/Nexhas28/papermon/blob/v1.14.2/mods/papermon/renderer.lua#L187-L198) for lighting. Its public battle view only returns the finished colour image. For **1.14.1–1.14.2 and 1.15.0–1.15.2** the [RTC adapter](../field_rush/papermon_depth.lua) temporarily wraps `love.graphics.setCanvas` during the synchronous `battle.draw` call to identify that texture. It forwards every call and restores the previous function even if drawing fails. It samples the texture on the GPU for that frame. Papermon retains ownership.

RTC derives distance from the projected tile size and lens angle. The shader compares each sprite pixel and point on the terrain mesh against [Papermon’s depth projection](https://github.com/Nexhas28/papermon/blob/v1.14.2/mods/papermon/light.glsl#L295-L339). A missing, ambiguous or incompatible texture leaves the 3D view usable without occlusion. On unknown versions RTC skips the graphics hook entirely. Before adding a release to the observer list, check the battle draw path in `main.lua` and compare `camera.lua`, `light.glsl`, `lens.glsl` and the depth attachment in `renderer.lua` with the last verified release. Run `--cases attacks occlusion cover compatibility` with the new ZIP. The 1.15.0 and 1.15.1 releases have the same renderer, camera, light and lens files as 1.15.2. Those two versions were checked by source comparison only.

The [combat view](../combat/view.lua) supplies a ground position for airborne shots. A continuous beam uses both endpoints at its launch height. Its depth varies along the projected line, so a tree can hide the middle while the far end stays visible. Ground effects and guides use one sample per tile on flat ground. RTC refines the mesh to four-pixel spacing near changes in elevation and one pixel at abrupt drops, skipping triangles across vertical faces. The extra samples affect drawing only. A shot still follows the original collision rules.

[Grouped fire](../field_rush/papermon_flames.lua) has its own mesh. RTC samples the ground under each flame source, including the recent path of a moving jet. It blends those heights across the plume, so Flamethrower, Ember and fire rings can span the gaps left by steep terrain. Cooling fire keeps its last source positions. A moving Fire Blast uses the ground under the shot, even when the cooling trail extends far behind it. Burning grass and cinder trails draw upright flames at each patch, with the glow on the ground. This uses the same projection and depth data as other effects.

Hydro Pump and Surf follow the ground. RTC projects the airborne drops separately at their current height and draws them in one batch. During a send-out or recall, the shader uses the nearest point on the visible part of the curved trail to check the depth of its core, glow and tip.

Earthquake, Magnitude and Seismic Toss use the [same ridge shape](../combat/ground_moves.lua) in both views. The 3D renderer samples a copy of the map and its surface effects before drawing fighters. It checks depth at the destination and source of each displacement to keep nearby scenery out of the ripple. If depth is unavailable, RTC skips the displacement. Vine Whip, Bind and Mega Drain project their endpoints separately. Aurora Beam and Thunderbolt use the clipped length of the ray. Thunder Wave follows the terrain across its widening arc. Double Team, Substitute and dodge trails use their own footprints without fighter outlines. Rain and hail cover the viewport, and Confusion and Psychic scale their distortion with the battle camera.

### Optional Papermon change

[Papermon PR #98](https://github.com/Nexhas28/papermon/pull/98) proposes `exports.battle.depth()` returning the current **readable depth canvas and positive clip scale** (currently `0.018`). RTC already supports this proposed method and prefers it over observing graphics calls. It passed the same FireRed tests in a disposable Papermon copy. The released versions through 1.15.2 lack this method.

* In `renderer.lua`, store the existing depth canvas on the battle context alongside the final call to `keep`. In `main.lua`, add the accessor beside `project`. Clear the reference before each attempted view, on the next field draw and on invalidation. Return nothing when no successful view is current.
* Consumers may sample the canvas in the same UV coordinates as the colour image until the next view or field frame. They must leave its contents, sampler settings and lifetime to Papermon. The scale converts camera depth to clip-space Z before the perspective divide.
* This preserves the existing v1 `draw` and `project` return values. It requires no additional scene render, texture allocation, actor slots or RTC-specific callbacks.

## 2D fallback and SuperVoxel69

[SuperVoxel69 requires its world pipeline](https://github.com/bryanthaboi/supervoxel69/blob/v0.1.16/main.lua#L125-L165) and draws its own actors. Its [actor API](https://github.com/bryanthaboi/supervoxel69/blob/v0.1.16/lib/ActorCards.lua#L197-L223) offers cards, extra actors and meshes. The extra-actor provider has one slot. [Vivid's card integration](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/lib/voxel_cards.lua#L108-L126) shows how to submit a sprite during capture without taking that slot.

[RTC's adapter](../field_rush/compatibility.lua) temporarily bypasses the relevant renderer during a 2D fight in both [engine selectors](https://github.com/bryanthaboi/gen1recomp/blob/v0.4.21/src/render/Pipelines.lua#L373-L394). Leaving a field owner active without a drawing pass can produce a black frame. The adapter restores the selectors on teardown without changing saved levels or rebuilding the world. The player's **Battlefield** setting still decides between an overworld fight and an arena.

## Vivid Worlds and WoobOS

[Vivid Worlds tracks a pending spawn](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/lib/battle_trigger.lua#L275-L412). A win with no start notification can mean the engine refused the encounter. RTC now calls the bridge's start callback once after its screen opens. It supplies the current fighters and parties on the bridge's start and end events, marked with `battle.fieldRush`. It does not start a second battle. The defeated spawn is removed by Vivid Worlds. RTC hides the wild sprite by its encounter ID. Unrelated spawns keep their own renderers, positions and poses.

In Papermon 3D and flat overworld battles, a Vivid companion on the bench stays beside the trainer until it joins combat. RTC matches the displayed companion to its battle party entry by personality and species. Once sent out, it stays off the field as a follower through recalls. Vivid resumes control after combat. The bundled Mystery Dungeon Follower uses the first party member, so its field copy is hidden when the lead fights.

For other mods, the [3D adapter](../field_rush/papermon.lua) reads `Follower.actor()` and the original `FieldEffects.collectActors` chain. It accepts upright actors with world-pixel `x` and `y`, a `renderer:draw` or an actor `draw` callback, and optional `renderer:drawSize` panel scaling. Sprites share scenery depth and sort with the fighters. Drawing a sprite adds no collision or camera target. The mod still owns its field actor data. RTC can suppress duplicates only for companions it can identify.

The Route 8 follower switch passed with Vivid Worlds 2.4.6 and Papermon 1.14.2 on gen1recomp 0.4.21. It also passed with Papermon 1.14.1, Vivid Worlds 2.4.6, WoobOS 1.5.6 and CapnJames95’s QoL Suite 0.3.16 on 0.4.20. A separate FireRed check on 0.4.21 used Papermon and the bundled Mystery Dungeon Follower. The lead appeared once in battle and resumed following afterward.

The [double and herd implementations](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/lib/engine_patch.lua) depend on native battle state. A diving bird and its fish fight together. A herd cheers and boosts its leader. [Sweet Scent lowers evasion](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/main.lua#L625-L642). Translating all three into RTC packs would lose those rules. The current detection uses version-specific exports. A stable encounter descriptor with group members, boosts and lure state would reduce that dependency. Safari rules and the RTC species range of 1–386 still apply.

In WoobOS, press **M** or **LB** from the field. To use RTC's Summary controls, turn off **Modern Menus → Summary** in WoobOS and leave the other menus on. The [modern screen](https://github.com/poooooby/woob_os/blob/v1.5.6/src/menus.lua#L150-L184) owns its selection and input. A supported action that receives the selected party member and lets RTC return to that screen would avoid guessing the cursor. The [journal](https://github.com/poooooby/woob_os/blob/v1.5.6/src/journal.lua#L162-L260) can count a win from the battle events. RTC supplies no turn-by-turn damage or knockout history for detailed news.

## Which QoL?

Start with **QoL Suite** for launcher reports. It has a [mod index entry](https://github.com/bryanthaboi/gen1recomp-mod-index/blob/main/mods/CapnJames95%40frlg-qol-suite/meta.json). The `frlg-qol-suite-0.3.16.zip` in [CapnJames95's collection v1.5.3](https://github.com/CapnJames95/gen1recomp-mod-releases/releases/tag/v1.5.3) and the [standalone release](https://github.com/CapnJames95/gen1recomp-qol-suite/releases/tag/v0.3.16) have identical SHA-256 digests. The suite has 35 components for all five Gen 3 games. The collection also ships seven other tools, which were outside this test.

[QoL Comp](https://github.com/Theeohn/QoL-Comp) is a separate implementation. Both packages change running, party actions, field moves and TM use. Test **one at a time** and record the launcher ID (`frlg-qol-suite` or `qol_comp`), version and enabled options with a bug report. GitHub download counts cover different time spans and cannot establish active installs or which package a player means.

RTC teaches moves through its own lesson flow. It now reads [Suite's enabled component](https://github.com/CapnJames95/gen1recomp-qol-suite/blob/v0.3.16/main.lua#L24-L31) or [Comp's option](https://github.com/Theeohn/QoL-Comp/blob/1.7.5/main.lua#L215-L221) when deciding whether to consume a TM. Reusable TMs still require a copy in the Bag. HMs stay reusable. Native battle menu and turn-speed options do not automatically change RTC.

## Reproduce the checks

[Build the RTC ZIP](guide.md#build-and-verify-locally), download individual mod release ZIPs and run on macOS. Each run creates a disposable profile. Repeat `--with-mod` to test a combination. An explicit `--cases` list overrides the default compatibility case.

```sh
python3 verify_field.py --game firered \
  --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" \
  --with-mod "/path/to/papermon-1.15.2.zip" \
  --with-mod "/path/to/vivid-worlds-v2.4.6.zip" \
  --with-mod "/path/to/woob_os-1.5.6.zip" \
  --with-mod "/path/to/frlg-qol-suite-0.3.16.zip" \
  --out build/compat/stack
```

For a dedicated FireRed check, use only the Papermon ZIP with the same game and ROM arguments and add `--cases double twins route16 arena-double occlusion cover elevation ridge surfaces crowd compatibility win water route-trainer catch switch forced`. The [occlusion case](../tests/occlusion.lua) captures the same poses with and without depth on Route 1. It measures visible pixels on an open path, under a tree, in standing grass and at the canopy edge. It compares covered and exposed portions of Hydro Cannon, Ice Beam and Bubble, checks a beam aimed toward the camera and verifies that aiming guides stay visible.

For the full field sweep, run FireRed or LeafGreen with Papermon alone and `--cases atlas islands`. Use separate output directories for each game. The [drivers](../tests/atlas.lua) save a screenshot per battle. Allow several minutes and about 160 MB per game.

* `atlas` stages one encounter on each of 412 field maps plus 49 additional Surf battles on maps with water and a water encounter table. It checks depth, projected fighter positions, puzzle tile restrictions and return to the field. The sweep advances combat without running unrelated map scripts. It samples one formation per surface and does not play through every story event or puzzle state.
* `islands` stages 16 trainer and scripted battles with imported trainer records or species, including the Kindle Road pair, Rocket Warehouse, Mewtwo, the three legendary birds, Lugia, Ho-Oh and Deoxys. Both suites use **Overworld only**. Both cases passed in FireRed and LeafGreen with Papermon 1.14.2 on gen1recomp 0.4.24. The 16 encounters also passed with Papermon 1.14.1 in LeafGreen.
* For longer FireRed checks with Papermon, run `--cases legend scripted roamer ghost mother tutorial rival pack duo tower-single tower-pair`. These [cases](../tests/field.lua) also check battle outcomes.

For the [full move sweep](../tests/moves3d.lua), use Papermon alone with `--cases moves3d --out build/moves3d` on FireRed or LeafGreen. The driver puts the images in the `catalog` subdirectory to keep them separate from the focused `attacks` captures. Allow several minutes and about 400 MB per game. The test selects one compatible caster per move from the imported library, sets up prerequisites such as sleeping or having a reserve, and stages all 353 moves in open ground and behind Route 1 trees. It checks that each cast starts, the 3D depth renderer stays active and combat exits cleanly. It also samples the delayed effects of Future Sight and Doom Desire. The 706 casts cover one matchup per move and sample specific frames. They do not verify every frame, species, outcome or camera angle.

For the visual suite, use FireRed and only Papermon with `--cases attacks scenery forest-trainer gym-trainer fish safari`. Allow several minutes. The output directory contains the PNGs and a log per case.

* [attacks](../tests/attacks.lua) stages 22 moves twice on Route 1. Compare each `-open.png` with its `-trees.png`. Extra frames capture wind-ups, Teleport and a dodge during Double Team. The driver checks real casts, selected status and weather states, and the depth renderer. It measures three terrain waves against a striped background and compares visible pixels for tethers, Aurora Beam, Thunderbolt and Thunder Wave in the two positions. The test keeps the real depth buffer while replacing the animated background. It also captures Earthquake and Aurora Beam with Cathode on when available. Inspect the other images visually.
* [scenery](../tests/scenery.lua) captures the opening and live play across 27 cases. It checks the camera, fighter positions on screen, player position after exit and Rock Tunnel before and after Flash. The test stages wild encounters even in places without wild spawns. It also uses the native fishing entry point in Pallet Town.
* [forest-trainer and gym-trainer](../tests/field.lua) play the actual trainer battles with **Overworld only**. The `fish` case checks the normal rod sequence and escape, and `safari` checks a paid visit with native capture rules.

Use `--cases paper_arenas` with Papermon alone on FireRed or LeafGreen for the [arena sweep](../tests/paper_arenas.lua). It captures all eight Kanto courts and all 14 generated themes in 3D and HGSS, checks that both fighters project into the frame, exercises pool entry and exit and triggers the five courts with pads. It forces the encounter terrain for generated layouts, including a synthetic underwater case. The latter checks the seabed renderer only. Papermon does not render RTC’s Hoenn battles.

To measure camera transitions, run [`--cases paper_perf`](../tests/paper_perf.lua) with Papermon alone and no other tests in progress. The Route 1 driver runs 3D, HGSS, HGSS and 3D in that order to expose first-use costs. Omit `--with-mod` for two flat encounters. Use the same window size when comparing runs.

In `paper_perf.log`, `FRAME_MS` shows the first frame, median, 95th percentile and longest interval for the field, battle entry, 240 live combat frames and the return pan. It measures one rendered frame per simulation step, including presentation. The first entry frame includes encounter setup. `START_WILD_MS` reports the time spent inside the battle bridge, which is already included in that frame. Timings vary with hardware and background activity.

With Papermon alone, run `--cases paper_courts` on FireRed or LeafGreen. The [camera and arena test](../tests/paper_courts.lua) captures Brock’s court in Pewter Gym and a Route 1 encounter with 3D and HGSS selected. It checks camera scale, depth, stable scenery coverage through a pan, return to the field, re-entry, and restoration of the original map, player and pipeline. Run `--cases boss` on FireRed to exercise Brock’s normal script and reserves.

For the gym and interior suite, use FireRed with Papermon alone and `--cases gym-trainer gym-cerulean gym-vermilion gym-saffron gym-celadon gym-fuchsia gym-cinnabar gym-viridian indoors`.

* The [leader cases](../tests/field.lua) use **Overworld only** and start battles through the leaders' scripts. The seven new cases mark earlier trainers defeated and preset Vermilion's switches for Lt. Surge. They check the opening camera, 3D depth through party changes, the final opponent, rewards and return to the field. Knockouts are forced to exercise the whole roster quickly.
* [indoors](../tests/indoors.lua) starts 24 encounters in 3D through the trainer bridge. It captures throws and live play, and verifies fighter placement and the player's return position. It checks the unsolved Vermilion gate, Cerulean pool, Fuchsia panel contact and Saffron's 31 active warps (30 pads and one exit). The engine treats two other entries beside the exit as ordinary floor.

For Rocket Hideout, Silph Co. and the League, run FireRed with Papermon alone and `--cases headquarters rocket league-lorelei league-bruno league-agatha league-lance league-champion league-rematch`.

* [headquarters](../tests/indoors.lua) stages 18 encounters across 15 maps, including Giovanni in both buildings and the Silph rival. It uses a scripted wild encounter for the empty lobby. It checks both states of a Card Key door on 3F, active warps, all 58 Hideout spin arrows, and the camera and landing positions as Rocket opponents join. It accelerates the reinforcement cooldown for the four-fighter shots.
* [rocket and the League cases](../tests/field.lua) run the game's trainer scripts. The Hideout B1F grunt calls for backup on the regular timer. After a knockout the test checks that the camera moves closer. Each League test starts separately at the entrance warp, follows the native walk, checks the 3D view through the six-member roster, and verifies the victory flag and rewards. The first Champion battle and rematch use the Blastoise team. Knockouts are forced. The tests stop before the Hall of Fame sequence.

The `cover` case stages attacks on Route 1 and counts pixels with scenery masking on and off. It checks Flamethrower along an open path and behind trees, the advancing and collapsing Hydro Pump wave, Water Gun impacts and airborne droplets. It also checks a seven-tile send-out on open ground and compares a throw, recall and Poké Ball at the tree line. The elevation case measures ground marks against Papermon’s projection at the Route 12 bridge edge and on either side of a simulated two-tile drop.

The [`ridge` case](../tests/fire_scenes.lua) compares Squirtle's visible height relative to its projected feet on the Route 12 dock and in open water. It also captures a swimmer behind the dock and Flamethrower on the boardwalk. All screenshots use real map elevations. For a separate check of the isolated flames, the test simulates a two-tile drop in `project`. It checks for gaps and sudden jumps through the middle of the jet during the cast and while it cools, then checks a fire ring across the same drop.

With both Papermon and Vivid Worlds enabled, add `--cases visitors compatibility` to the command above. The [`visitors` case](../tests/visitors.lua) stages a visible Squirtle encounter near the Route 8 twins, Pikachu and Oddish. It checks emotes, both custom draw callbacks, a reserve Bulbasaur switching in, the flat actor list and the return to exploration. It also checks that the two bystanders remain in Vivid’s pool and the encounter spawn leaves it.

The [`crowd` case](../tests/crowd.lua) records a wild fight beside the Route 8 twins. It checks that Charmander stops at the visible twin’s tile, walks around it and trades hits with Squirtle. A separate still checks that an NPC in Lavender Town lines up with its collision body when the neighboring map loads. The `double` case checks that each twin appears once when they participate. To encode the wild battle, use `crowd-%04d.png` in the command below with your output folder.

To record the crossing, run the FireRed check with Papermon alone and `--cases shore --out build/shore`. The [driver](../tests/shore.lua) steers Squirtle between two docks on Route 12 and back, pausing in the channel in each direction. It checks the duration of both entries and exits and writes 60 PNGs per second. Use a fresh output folder for each recording. To play the frames at game speed, encode them with FFmpeg.

```sh
ffmpeg -framerate 60 -start_number 1 -i build/shore/shore-%04d.png \
  -c:v libx264 -crf 14 -pix_fmt yuv420p -movflags +faststart build/shore/crossing.mp4
```

The [`surfaces` case](../tests/terrain_scenes.lua) stages a series of effects on the same Route 8 path. It checks Rock Tomb before and after damage, temporary walls, sludge and webbing, water freezing and melting, and planted grass catching fire. It measures obstacle edges against the projected sprite pixel grid. It calls the combat grid and obstacle code directly so the effects can be compared with a fixed camera.

The compatibility case moves the lead while checking the trainer stays put, inspects both fighters’ projected positions and simulates a declined view mid-fight. The Route 3 trainer case forces the overworld and checks a two-opponent victory, rewards and the trainer flag. The Route 8 double battle checks both trainers’ throws, target switching and victory. It freezes the action to check all four projected positions with the second pair spread east–west and north–south. The 1 vs 2 and Route 16 cases check trainer ownership and recalls. The forced arena case checks trainer placement and framing in the generated arena.

The [compatibility case](../tests/compatibility.lua) checks loaded mods, the field shortcut, a staged wild encounter, a forced knockout with EXP, a separate arena escape, event counts and cleanup. It captures screenshots for inspection. With the relevant mods it also checks a wounded spawn's identity, stats and item, despawn, native special encounter starts, the journal, forced replacement and TM consumption with each setting. Special encounters are aborted after verifying native handoff. The TM check uses FireRed or LeafGreen's item API.

In FireRed, Route 1 Ember and Water Gun tests and the Route 3 trainer battle ran in 3D. An earlier Papermon 1.14.1 combination also passed the compatibility case with Battle Scenes 1.14.1 enabled. Earlier runs covered the eight Kanto Gym layouts in 2D with Papermon and Battle Scenes and separate wild and Known Moves checks for each QoL package. Emerald covered Vivid Worlds. The engine logged a SuperVoxel69 warning about an undeclared `src.link.Json` import. Its map build and rendering checks still passed.

These are targeted tests. Other games, platforms, renderer levels, combinations, extended species, full campaigns and the full set of optional settings remain unverified.
