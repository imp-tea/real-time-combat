# Release checklist

The checked-in download in `dist/` works as soon as the repository is public on `main`. The version tag is a separate publishing step for GitHub Releases and the engine's update checker. Never attach the local `combat.rtc`, ROMs, saves, screenshots or a ZIP from an older private build.

1. Check the [latest stable engine](https://github.com/bryanthaboi/gen1recomp/releases/latest). When upgrading, review battle and rendering changes, then update the list of tested engine revisions in `pack_field.py`, the manifest's `game_version`, the manifest test, the workflow checkout and the guides together. Leave upstream files untouched.
2. Set the mod version in `field_rush/manifest.json`. Keep the internal ID `field_rush` so the launcher can update existing installations. Update download links, installation instructions and the two explicit exceptions in `.gitignore`. Check the version fingerprint in `field_rush/import/cache.lua` when changing the cache format.
3. Build with a clean checkout, audit both copies and follow the [integration checks](guide.md#build-and-verify-locally). The package tests compare the ZIP contents with the source files. Only the data and gameplay tests require local games. Generate the private reference using the [comparison instructions](guide.md#compare-with-kanto-rush) first or omit `--reference` to run without the extra comparison.

```sh
python3 pack_field.py
python3 tests/field_package.py --luajit luajit
python3 pack_field.py --release
python3 tests/field_package.py --zip dist/real-time-combat-0.9.4.zip --luajit luajit
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --zip dist/real-time-combat-0.9.4.zip --reference build/combat.rtc --keep-going
```

4. Import the intact ZIP, supply Red Rescue Team in the launcher and play a wild and trainer battle on a disposable save. Try an update over an existing installation. Confirm both a preserved assignment and an enabled companion mod.
5. Review the Git diff, including untracked files. Commit the source, tests, docs, workflow and the audited ZIP and checksum. Push the branch when ready. The [workflow](../.github/workflows/mod.yml) runs its public checks on pull requests and pushes to main.
6. To publish a GitHub Release, push a tag matching the version, such as `v0.9.4`, on the tested commit. The workflow verifies the version before publishing the two files from `dist/`. Check that `real-time-combat-0.9.4.zip` is the only ZIP attached and that its SHA-256 file is present. The launcher falls back to the first ZIP when the filename differs from the internal mod ID.
