"""Build and play the local dev branch in its own macOS LÖVE profile."""
import argparse
import fcntl
import os
from pathlib import Path
import subprocess
import sys

import pack_field

SOURCE = Path(__file__).resolve().parent
IDENTITY = "real-time-combat-dev"
PROFILE = Path.home() / "Library/Application Support/LOVE" / IDENTITY
GAMES = pack_field.MANIFEST["games"]
ROM_LABELS = {"firered": "Fire Red", "leafgreen": "Leaf Green", "ruby": "Ruby",
              "sapphire": "Sapphire", "emerald": "Emerald", "pmd": "Red Rescue Team"}


def rom(repo, game):
    # Only needed to initialize a missing import. The engine validates the ROM.
    for folder in (repo / ".local/inputs", repo / "ROMs", repo.parent,
                   repo.parent / "kanto-rush/ROMs"):
        for path in sorted(folder.glob("*.gba")):
            if path.stem.lower() == game or ROM_LABELS[game].lower() in path.name.lower():
                return str(path)
    raise RuntimeError(f"Put your {ROM_LABELS[game]} .gba in {repo / '.local/inputs'}")


def launch(repo, args):
    engine = repo / ".local/engine-0.4.26"
    if not engine.is_dir():
        engine = repo / ".local/engine-0.4.21"
    if not engine.is_dir():
        engine = repo / ".local/engine"
    love = repo / ".local/love.app/Contents/MacOS/love"
    # The engine checks its own source and parent for portable mode. The
    # installer uses a different source directory, so check both here.
    for folder in (engine, engine.parent, engine.resolve(), engine.resolve().parent, SOURCE / "dev", SOURCE):
        if (folder / "portable.txt").exists():
            raise RuntimeError(f"Portable mode would bypass the dev profile ({folder})")
    out = repo / "build/dev"
    out.mkdir(parents=True, exist_ok=True)
    archive = out / pack_field.OUTPUT.name
    print("Building Real Time Combat from local dev…", flush=True)
    pack_field.package(engine, archive)
    sys.stdout.flush()
    # Catch unfinished Lua edits before replacing the installed mod.
    compiler = repo / ".local/bin/luajit"
    if compiler.is_file():
        modules = [str(p) for folder in ("combat", "field_rush", "dev")
                   for p in (SOURCE / folder).rglob("*.lua")]
        subprocess.run([compiler, "-e", "for p in io.lines() do assert(loadfile(p)) end"],
                       input="\n".join(modules), text=True, check=True)
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("POKEPORT_", "RTB_", "RTC_"))}
    env["POKEPORT_IDENTITY"] = IDENTITY

    def run_setup(game, task, **extra):
        log = out / f"{game}-{task}.log"
        print(f"{game}: {task}…", flush=True)
        with log.open("w") as stream:
            result = subprocess.run([love, engine], cwd=repo, stdout=stream, stderr=subprocess.STDOUT,
                                    env=dict(env, POKEPORT_BACKGROUND="1", POKEPORT_VERSION=game, **extra),
                                    timeout=600)
        if result.returncode or (task != "import" and "RTC save ready" not in log.read_text()):
            raise RuntimeError(f"{game} {task} failed. See {log}\n{log.read_text()[-900:]}")

    for game in GAMES:
        marker = PROFILE / game / "rom-cache.complete"
        if not marker.is_file():
            run_setup(game, "import", POKEPORT_IMPORT_ROM=rom(repo, game), POKEPORT_IMPORT_ONLY="1")
            if not marker.is_file():
                raise RuntimeError(f"Could not import {game}. Check the selected ROM.")

    install = dict(env, RTC_ENGINE=str(engine), RTC_PACKAGE=str(archive))
    if not (PROFILE / "mods/field_rush/baseroms/pmd.gba").is_file():
        install["RTC_PMD"] = rom(repo, "pmd")
    subprocess.run([love, SOURCE / "dev"], env=install, cwd=repo, check=True, timeout=90)
    for game in GAMES:
        if args.fresh == game or not any((PROFILE / "saves" / game).glob("slot*.lua")):
            run_setup(game, "save", POKEPORT_DRIVER=str(SOURCE / "dev/seed_party.lua"),
                      POKEPORT_SPEED="6", RTC_FRESH="1" if args.fresh == game else "0")
    if not args.setup_only:
        print("RTC DEV — choose your game and Continue. Keep this window open.", flush=True)
        subprocess.run([love, engine, "--launcher", "--game=" + (args.fresh or "firered")],
                       cwd=repo, env=env, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repo", type=Path)
    parser.add_argument("--fresh", choices=GAMES, help="add and select a new pre-Gym slot for one game")
    parser.add_argument("--setup-only", action="store_true", help="prepare without opening the launcher")
    args = parser.parse_args()
    if sys.platform != "darwin" or PROFILE.is_symlink():
        raise RuntimeError("Expected a dedicated macOS dev profile")
    PROFILE.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (PROFILE / "rtc-dev.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("RTC Dev is already running. Quit it before rebuilding.")
            return
        launch(args.repo.resolve(), args)


if __name__ == "__main__":
    main()
