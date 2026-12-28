"""Exercise the packaged Real Time Combat ZIP in fresh, isolated FireRed profiles on macOS."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import uuid

from pack_field import DATA, OUTPUT, check_engine

ROOT = Path(__file__).resolve().parent
CASES = ("control", "win", "trainer", "switch", "forced", "catch", "box", "loss",
         "learn", "evolve", "passive", "reload", "run", "double", "rival",
         "scripted", "legend", "camera", "settings", "moves", "controls", "terrain", "water", "scroll", "book",
         "paired", "solo", "challenge", "safari", "safari-aim", "safari-last",
         "tutorial", "ghost", "mother", "roamer", "park", "fish", "pack", "duo",
         "boss", "league", "league-room", "tower-single", "bench", "rocket", "machine", "full-moves", "tm", "tm-reload", "tutor", "grant", "candy",
         "nickname", "metapod", "services", "between", "stop", "twins", "route16", "owners", "rematch", "tower-pair", "safari-catch")
LOVE = Path.home() / "Library/Application Support/LOVE"


def verify(args):
    engine = args.engine.resolve(strict=True)
    check_engine(engine)
    identity = "rtb-test-" + uuid.uuid4().hex
    temp = LOVE / identity
    keep = args.demo or args.doubles_demo or args.safari_demo
    suffix = "safari" if args.safari_demo else "doubles" if args.doubles_demo else "demo"
    demo = LOVE / ("real-time-combat-firered-" + suffix)
    if temp.exists() or temp.is_symlink() or (keep and (demo.exists() or demo.is_symlink())):
        raise RuntimeError("Refusing to replace an existing profile")
    env = {k: v for k, v in os.environ.items() if not k.startswith(("POKEPORT_", "RTB_"))}
    out = args.out or ROOT / "build" / ("playtest" if args.demo else suffix if keep else "field")
    out = out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    if args.with_mew:
        env["RTB_WITH_MEW"] = "1"
    env.update(POKEPORT_BACKGROUND="1", POKEPORT_IDENTITY=identity, POKEPORT_VERSION="firered", POKEPORT_SPEED="6",
               RTB_MOD="field_rush", RTB_ZIP=str(args.zip.resolve(strict=True)),
               RTB_DATA=str(args.data.resolve(strict=True)),
               RTB_OUT=str(out))

    def launch(name, **extra):
        path = out / (name + ".log")
        with path.open("w") as log:
            run = subprocess.run([args.love.resolve(), engine], env={**env, **extra}, cwd=ROOT,
                                 stdout=log, stderr=subprocess.STDOUT, timeout=180)
        text = path.read_text(errors="replace")
        if (run.returncode or (name != "import" and "PASS " not in text)
                or any(e in text for e in ("Field preparation:", "Field recovery:", "Moves page:", "hot-path pcall failed", "driver error:",
                                           "field_rush failed:", "[field_rush] undeclared"))):
            raise RuntimeError(f"{name} failed, see {path}\n{text[-600:]}")
        print("PASS", name, flush=True)

    try:
        launch("import", POKEPORT_IMPORT_ROM=str(args.rom.resolve(strict=True)), POKEPORT_IMPORT_ONLY="1")
        cases = ["demo", "continue"] if args.demo else list(args.cases)
        if args.doubles_demo:
            cases = ["doubles-demo", "doubles-continue"]
        if args.safari_demo:
            cases = ["park-demo", "park-continue"]
        if "control" in cases:
            cases.remove("control")
            launch("control", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE="control")
        launch("install", POKEPORT_DRIVER=str(ROOT/"tests/install.lua"))
        for save, reload in (("passive", "reload"), ("tm", "tm-reload")):
            if reload in cases and save not in cases[:cases.index(reload)]:
                cases.insert(cases.index(reload), save)
        failures = []
        for name in cases:
            try:
                launch(name, POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE=name)
            except (RuntimeError, subprocess.TimeoutExpired) as error:
                if keep or not args.keep_going:
                    raise
                failures.append(name)
                print(error, flush=True)
        check_engine(engine)
        if failures:
            raise RuntimeError("Failed cases: " + ", ".join(failures))
        if keep:
            temp.rename(demo)
            print("Created", demo)
    finally:
        if temp.is_dir() and not temp.is_symlink():
            shutil.rmtree(temp)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--love", type=Path, default=ROOT/".local/love.app/Contents/MacOS/love")
    parser.add_argument("--engine", type=Path, default=ROOT/".local/engine")
    parser.add_argument("--zip", type=Path, default=OUTPUT)
    parser.add_argument("--data", type=Path, default=DATA)
    parser.add_argument("--out", type=Path, help="Folder for test logs and screenshots")
    parser.add_argument("--with-mew", action="store_true", help="Also enable the stock Mew Starter example")
    parser.add_argument("--keep-going", action="store_true", help="Run remaining cases after a test failure")
    parser.add_argument("--rom", type=Path, required=True)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--demo", action="store_true", help="Keep a new, separate Route 1 practice profile")
    selection.add_argument("--doubles-demo", action="store_true", help="Keep a separate Route 8 practice profile")
    selection.add_argument("--safari-demo", action="store_true", help="Keep a separate Safari gate practice profile")
    selection.add_argument("--cases", choices=CASES, nargs="+", default=CASES)
    if sys.platform != "darwin":
        parser.error("The temporary profile paths are specific to macOS.")
    verify(parser.parse_args())
