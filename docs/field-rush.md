# Field Rush for FireRed

## Play the practice save

Double-click [Play-Field-Rush.command](../Play-Field-Rush.command) on this Mac. Choose **Continue**, then walk back and forth through the grass on Route 1. This throwaway save starts with level 10 Charmander, Squirtle and Bulbasaur and ten Poké Balls. It skips story setup. Keep it separate from a campaign you care about.

Tap Tab until **Ember** appears, then hold Z. The upper bars show HP and stamina. Each fighter’s current passive appears below the bars. To try a different Pokémon, press Esc, select a switch with the arrows and press Z.

| Action | Default keyboard | Engine button |
| --- | --- | --- |
| Move your Pokémon | Arrows or WASD | D-pad |
| Attack with automatic aim | Hold Z | A |
| Dodge | X | B |
| Cycle moves | Tab or Shift | Select |
| Pause for switch, ball, run or resume | Esc | Start |
| Choose a menu option | Arrows, then Z | D-pad, then A |
| Cancel or skip a new move | X | B |

The shortcut uses the local clean engine in `.local/engine` and the dedicated LÖVE identity `field-rush-firered-demo`. It loads the installed mod from that profile. No Kanto Rush installation is needed at play time. The [ZIP](../build/field_rush.zip) includes locally extracted graphics and data. Keep it private.

## What is running

* The FireRed overworld remains visible while normal field interaction pauses. The mod samples walkability, grass and water around the player. The fight stays inside a single screen. The camera does not follow the fighters across map boundaries.
* Kanto Rush’s simulation runs at 120 steps per second. The ZIP includes its generated move library, sprite sheets, collision and damage logic, stamina, timed status effects, move behaviors and passive modules. The HUD, controls and FireRed integration are specific to this prototype. Attacks spend stamina and preserve PP.
* Ordinary wild encounters and trainer singles can use the field, including trainers who send out several Pokémon in sequence. Native helpers handle EXP, learning moves, evolution, catches, storage and prize money. The engine’s completion callback resumes events and handles trainer flags and losses.
* The mod skips doubles, link play, Safari, the early rival and several scripted or special cases. Parties without a supported move on each usable Pokémon and encounters without enough room can also fall back to the regular battle. Only moves matched in the library appear in the move selector.
* Switching rebuilds the arena and resets positions, stamina and transient effects. Enemy AI is basic. Capture skips nicknames, uses a simplified turn and terrain model, and running always succeeds. General item use, boss tactics, full audiovisual parity, every move interaction and a full story run remain unverified or incomplete.

## How the handoff works

The manifest requests `engine_internals`. [main.lua](../field_rush/main.lua) wraps the Gen 3 battle bridge in memory. For an eligible start it skips the fade and temporarily substitutes a function for `Battle.start` while the native bridge prepares its party and callback. It restores the function before running the simulation. The mod pushes its own screen, then pops it and calls the captured completion callback once with `win`, `lose`, `catch` or `run`. The original engine files stay unchanged.

This depends on private functions, a synchronous start, and the bridge’s pending completion state in **v0.4.18**. A different release or another mod wrapping those functions may conflict. The mod blocks saving during a field battle and attempts native recovery on simulation errors. Recovery cannot roll back rewards or inventory changes already applied. Test with disposable saves.

## Type passives

[The adapter](../field_rush/field.lua) calls Kanto Rush’s resolver with a temporary record containing the species, personality and both parts of the original trainer ID. This recreates the default without rolling the game RNG. During field combat the temporary battler has native ability zero and uses the resolved passive. The stored Pokémon keeps its normal ability for native battles and the stock Summary screen.

A deliberate choice goes into `session.modData.field_rush.passives`, indexed by original trainer ID, secret ID, personality and species. This travels with the engine save. Party position is irrelevant. An evolved species gets its own roll, and clones with identical keys share a choice. Trade behavior and exports to cartridge saves have not been tested.

After the first field battle initializes the adapter, the mod exposes `passiveFor(mon)` and `setPassive(mon, id)` through its exports. The setter accepts only IDs in that species’ pool outside battle. There is no Ability Capsule menu yet. The automated test selects Cinder Step, saves, starts a fresh process, loads the save and checks for the fire trail on dodge.

## Build and verify locally

This checkout uses LÖVE 11.5 on macOS, clean gen1recomp v0.4.18 at `ef5998e416fdba9b3c2dd0e881c074df22596ca7` and generated Kanto Field Battles 0.34.0 files in the `kanto-rush-dev` profile. [The packer](../pack_field.py) reads those files and extracts the matching stock foe constructor from the release. It writes only to `build/`. Rebuilding the ZIP does not update installed copies.

```sh
python3 pack_field.py
python3 verify_field.py --rom /path/to/FireRed.gba
```

The [driver](../tests/field.lua) stages specific parties and locations in a temporary profile. It walks through grass to roll encounters or talks to a real Viridian Forest trainer. It checks the native battle before installing the ZIP, then tests field combat, switching, trainer progress, party and PC catches with Master Balls, whiteout, learning Ember, evolution, passive persistence and fleeing. Logs and screenshots are local in `build/field/`.

Use `--cases control win reload` for a shorter check. The verifier saves a passive override before the reload case. Use `--demo` separately to create the practice profile on a Mac without one. It refuses to replace an existing profile.
