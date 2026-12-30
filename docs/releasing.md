# Release checklist

Work on `dev` and keep `main` on the stable release. Prepare and test the next version on `dev`. Wait for the maintainer to approve the release before merging into `main` or pushing a version tag.

**Push only the tag to publish.** GitHub Actions creates the release, uses `INSTALL.md` for its notes and attaches the two files from `dist/`. Skip GitHub’s **Draft a new release** button. Creating a second release for the same tag caused earlier publishing errors. Never attach the local `combat.rtc`, ROMs, saves, screenshots or a ZIP from an older private build.

1. Check the [latest stable engine](https://github.com/bryanthaboi/gen1recomp/releases/latest). Review battle and rendering changes before adding an exact build revision in `pack_field.py`. Update the workflow checkout, manifest tests and guides. Keep the launcher's compatibility range separate from build pins. Change the range in both the manifest and packer only when the compatibility boundaries change. Leave upstream files untouched.
2. Set the mod version in `field_rush/manifest.json`. Keep the internal ID `field_rush` so the launcher can update existing installations. Update download links, installation instructions and the two explicit exceptions in `.gitignore`. Check the version fingerprint in `field_rush/import/cache.lua` when changing the cache format.
3. Build with a clean checkout, audit both copies and follow the [integration checks](guide.md#build-and-verify-locally). With LuaJIT, the package tests run Modkit's strict validation, lint and strict Gen 3 check on the unpacked ZIP. Only the data and gameplay tests require local games. Regenerate the [private reference](guide.md#compare-with-kanto-rush) when the move rules change or omit `--reference` to skip the extra comparison.

```sh
python3 pack_field.py
python3 tests/field_package.py --luajit luajit
python3 pack_field.py --release
python3 tests/field_package.py --zip dist/real-time-combat-1.1.0.zip --luajit luajit
python3 verify_field.py --rom "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --zip dist/real-time-combat-1.1.0.zip --reference build/combat.rtc --keep-going
```

4. Import the intact ZIP, supply Red Rescue Team in the launcher and play a wild and trainer battle on a disposable save. Try an update over an existing installation. Run the [FireRed upgrade check](guide.md#build-and-verify-locally) with the previous release ZIP and a companion. Confirm the save, assignment, enabled companion, Red Rescue Team import and cache survive replacement. Run the default suite in all five games, then repeat the [two FireRed mod combinations](mod-compatibility.md#reproduce-the-checks). Check Papermon camera transitions separately with `--cases paper_perf` on an idle machine.
5. Review the Git diff, including untracked files. Commit the source, tests, docs, workflow and the audited ZIP and checksum on `dev`. Keep only the current version tracked in `dist/`. The [workflow](../.github/workflows/mod.yml) runs its public checks on pull requests and pushes to `main`.
6. Once approved, push `dev`, merge it into `main`, push `main` and wait for the **check** job on that commit to pass. In GitHub Desktop, select **History** on `main`, right-click that verified commit, choose **Create Tag**, enter the version with a leading `v` (for example `v1.1.0`) and **Push origin**. Alternatively use `git tag -a v1.1.0 -m "Real Time Combat v1.1.0" main` followed by `git push origin refs/tags/v1.1.0`. Use the current version in both commands.
   Wait for the tag’s **check** and **release** jobs. The workflow compares both downloads byte for byte with the checked-in ZIP and checksum. An existing release passes only if it is public, stable and has exactly those two matching files. Re-run a transient failure from Actions. If a published ZIP is wrong, fix it on `dev` and issue a new patch version.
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
