# Release checklist

Work on `dev` and keep `main` on the stable release. Prepare and test the next version on `dev`. Wait for the maintainer to approve the release before merging into `main` or pushing a version tag.

The checked-in download in `dist/` works as soon as the repository is public on `main`. The version tag is a separate publishing step for GitHub Releases and the engine's update checker. Never attach the local `combat.rtc`, ROMs, saves, screenshots or a ZIP from an older private build.

1. Check the [latest stable engine](https://github.com/bryanthaboi/gen1recomp/releases/latest). When upgrading, review battle and rendering changes, then update the list of tested engine revisions in `pack_field.py`, the manifest's `game_version`, the manifest test, the workflow checkout and the guides together. Leave upstream files untouched.
2. Set the mod version in `field_rush/manifest.json`. Keep the internal ID `field_rush` so the launcher can update existing installations. Update download links, installation instructions and the two explicit exceptions in `.gitignore`. Check the version fingerprint in `field_rush/import/cache.lua` when changing the cache format.
3. Build with a clean checkout, audit both copies and follow the [integration checks](guide.md#build-and-verify-locally). With LuaJIT, the package tests run Modkit's strict validation, lint and strict Gen 3 check on the unpacked ZIP. Only the data and gameplay tests require local games. Regenerate the [private reference](guide.md#compare-with-kanto-rush) when the move rules change or omit `--reference` to skip the extra comparison.

```sh
python3 pack_field.py
python3 tests/field_package.py --luajit luajit
python3 pack_field.py --release
python3 tests/field_package.py --zip dist/real-time-combat-0.10.0.zip --luajit luajit
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --zip dist/real-time-combat-0.10.0.zip --reference build/combat.rtc --keep-going
```

4. Import the intact ZIP, supply Red Rescue Team in the launcher and play a wild and trainer battle on a disposable save. Try an update over an existing installation. Confirm both a preserved assignment and an enabled companion mod.
5. Review the Git diff, including untracked files. Commit the source, tests, docs, workflow and the audited ZIP and checksum on `dev`. Keep only the current version tracked in `dist/`. The [workflow](../.github/workflows/mod.yml) runs its public checks on pull requests and pushes to `main`.
6. Once approved, merge `dev` into `main` and wait for the checks on `main` to pass. Push a tag matching the version, such as `v0.10.0`, on that verified `main` commit. The workflow verifies the version before publishing the two files from `dist/`. Check that `real-time-combat-0.10.0.zip` is the only ZIP attached and that its SHA-256 file is present. The launcher falls back to the first ZIP when the filename differs from the internal mod ID.
7. Return to `dev` and bring it up to date with the released commit before starting the next change.

## Mod index

For the first listing, follow the [index submission checklist](https://github.com/bryanthaboi/gen1recomp-mod-index/blob/main/CONTRIBUTING.md#before-you-submit). Use the display title Real Time Combat and the manifest ID `field_rush`. Submit only `mods/ImpTea@field_rush/meta.json`, `description.md` and the optional thumbnail in the index repository. Disclose the separate Red Rescue Team import and the effects on link play. Keep the games, engine versions, profile and permissions in sync with the packaged manifest.

Once the release is public, compare its ZIP with the audited checksum. From the index checkout, run the checks against the proposed folder. Confirm the sandbox scan actually reads the new release. A skipped download proves nothing about the ZIP.

```sh
entry=mods/ImpTea@field_rush
node scripts/clean-utf8.mjs "$entry"
node scripts/check-duplicates.mjs
node scripts/check-blocklist.mjs
node scripts/validate.mjs "$entry"
node scripts/check-links.mjs "$entry"
node scripts/scan-lua.mjs "$entry"
```

The index checks `imp-tea/real-time-combat` releases nightly when automatic version checking is enabled. Further index pull requests are for listing changes such as compatibility, permissions or new installation requirements.
