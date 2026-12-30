# Playing Real Time Combat with other mods

These results apply to **RTC on `dev`**, tested with released mod ZIPs on gen1recomp **v0.4.21** on macOS. The published **RTC 1.0.0** predates these changes. With that download, use the flat renderer and set Papermon to **OFF** with **F7** before a fight.

## What works and where to contribute

| Mod tested | Behavior on this branch | Work remaining and likely upstream needs |
| --- | --- | --- |
| [Papermon HD-2D 1.14.1](https://github.com/Nexhas28/papermon/releases/tag/v1.14.1) | Explore in 3D, fight in 2D, return to the previous view. FireRed and LeafGreen are the common games. | No PR needed for this mode. A 3D fighter prototype looks feasible in RTC. Full effects, camera and terrain support are a large project that may need new Papermon hooks. |
| [Vivid Worlds 2.4.6](https://github.com/poooooby/wilds-of-hoenn/releases/tag/v2.4.6) | Ordinary visible encounters can use RTC. Herd leaders with support, wild doubles and Sweet Scent encounters stay turn-based. | No PR needed for ordinary encounters. Medium to high effort for special encounters. Ask for a supported way to read encounter details before implementing them. |
| [CapnJames95 QoL Suite 0.3.16](https://github.com/CapnJames95/gen1recomp-qol-suite/releases/tag/v0.3.16) | Field combat, Known Moves and the Reusable TMs setting work in FireRed. | Low effort for core support. Port any desired battle shortcuts or pacing changes individually in RTC. |
| [Theeohn QoL Comp 1.7.5](https://github.com/Theeohn/QoL-Comp/releases/tag/1.7.5) | Same checks passed with its own Keep TMs setting. | Low effort for core support. Features such as picking a lead during the native intro would need an RTC equivalent. |
| [WoobOS 1.5.6](https://github.com/poooooby/woob_os/releases/tag/v1.5.6) | Field shortcut, wild victory count and forced replacement work. Modern Summary misses the Known Moves shortcut. | Medium effort for full menu integration. A Summary action for other mods would be a useful WoobOS PR. |
| [SuperVoxel69 0.1.16](https://github.com/bryanthaboi/supervoxel69/releases/tag/v0.1.16) | Explore in voxels, fight in 2D, return to voxels. Let its map cache finish building first. | No PR needed for this mode. Native voxel battles are a large project. Try actor cards first, then identify missing rendering hooks. |

Use **one field renderer**. [Papermon declares a conflict with SuperVoxel69](https://github.com/Nexhas28/papermon/blob/v1.14.1/mods/papermon/manifest.json). Finish any first-run prompts before testing. Keep a backup of your save.

Two FireRed combinations passed the same encounter, replacement, renderer restoration and TM checks.

| Renderer | Encounters | Menus | QoL |
| --- | --- | --- | --- |
| Papermon HD-2D | Vivid Worlds | WoobOS | CapnJames95 QoL Suite |
| SuperVoxel69 | Vivid Worlds | WoobOS | Theeohn QoL Comp |

## Why 2D battles work

The clipping in Papermon is real. The [generic effect path](https://github.com/Nexhas28/papermon/blob/v1.14.1/mods/papermon/actors.lua#L624-L652) draws a callback into a 16-pixel-wide slot up to 16 pixels high. RTC uses those callbacks for fighters and effects. Papermon's [custom actor path](https://github.com/Nexhas28/papermon/blob/v1.14.1/mods/papermon/actors.lua#L312-L351) accepts a renderer with `drawSize` and a box up to 128×128. A first 3D experiment could draw two fighters this way on flat ground. It would still need to place attacks on the ground, handle occlusion and track both fighters with the camera. Temporary arenas use their own map and can keep the 2D fallback.

[SuperVoxel69 requires its world pipeline](https://github.com/bryanthaboi/supervoxel69/blob/v0.1.16/main.lua#L125-L165) and draws its own actors. Its [actor API](https://github.com/bryanthaboi/supervoxel69/blob/v0.1.16/lib/ActorCards.lua#L197-L223) offers cards, extra actors and meshes. The extra-actor provider has one slot. [Vivid's card integration](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/lib/voxel_cards.lua#L108-L126) shows how to submit a sprite during capture without taking that slot.

[RTC's adapter](../field_rush/compatibility.lua) temporarily bypasses the two named renderers in both [engine selectors](https://github.com/bryanthaboi/gen1recomp/blob/v0.4.21/src/render/Pipelines.lua#L373-L394). Leaving a field owner active without a drawing pass can produce a black frame. The adapter restores the selectors on teardown without changing saved levels or rebuilding the world. The player's **Battlefield** setting still decides between an overworld fight and an arena. Papermon Battle Scenes is a separate add-on for the native battle engine.

## Vivid Worlds and WoobOS

[Vivid Worlds tracks a pending spawn](https://github.com/poooooby/wilds-of-hoenn/blob/v2.4.6/lib/battle_trigger.lua#L275-L412). A win with no start notification can mean the engine refused the encounter. RTC now calls the bridge's start callback once after its screen opens. It supplies the current fighters and parties on the bridge's start and end events, marked with `battle.fieldRush`. It does not start a second battle. The defeated spawn is removed by Vivid Worlds. During combat, RTC hides the duplicate field actor and follower while leaving unrelated spawns alone.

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
  --with-mod "/path/to/papermon-1.14.1.zip" \
  --with-mod "/path/to/vivid-worlds-v2.4.6.zip" \
  --with-mod "/path/to/woob_os-1.5.6.zip" \
  --with-mod "/path/to/frlg-qol-suite-0.3.16.zip" \
  --out build/compat/stack
```

The [compatibility case](../tests/compatibility.lua) checks loaded mods, the field shortcut, a staged wild encounter, a forced knockout with EXP, a separate arena escape, event counts and cleanup. It captures screenshots for inspection. With the relevant mods it also checks a wounded spawn's identity, stats and item, despawn, native special encounter starts, the journal, forced replacement and TM consumption with each setting. Special encounters are aborted after verifying native handoff. The TM check uses FireRed or LeafGreen's item API.

Additional FireRed runs covered a wild victory using Ember, a trainer and all eight Kanto Gym layouts with Papermon and Battle Scenes, and separate wild and Known Moves checks for each QoL package. Emerald covered Vivid Worlds. The engine logged a SuperVoxel69 warning about an undeclared `src.link.Json` import. Its map build and rendering checks still passed.

These are targeted tests. Other games, platforms, renderer levels, combinations, extended species, full campaigns and the full set of optional settings remain unverified.
