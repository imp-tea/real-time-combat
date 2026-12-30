"""Exercise the packaged Real Time Combat ZIP in fresh, isolated Gen 3 profiles on macOS."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import uuid
from zipfile import ZipFile

from pack_field import OUTPUT, check_engine

ROOT = Path(__file__).resolve().parent
GEN3_DEFAULTS = ("gen3", "upgraded", "arenas", "regression")
GEN3_OPTIONAL = ("arena-survey", "compatibility", "occlusion", "elevation", "cover", "ridge", "shore", "crowd", "visitors", "surfaces", "attacks", "scenery", "indoors", "headquarters")
GEN3_CASES = (*GEN3_DEFAULTS, *GEN3_OPTIONAL)
KANTO_FIELDS = ("atlas", "islands", "moves3d", "party_perf", "paper_perf", "paper_courts", "paper_arenas")
CASES = (*GEN3_DEFAULTS, "arena-fish", "arena-pack", "arena-double", "auto-legend", "control", "win", "trainer", "switch", "forced", "catch", "box", "loss",
         "learn", "evolve", "passive", "reload", "run", "double", "rival",
         "scripted", "legend", "camera", "settings", "moves", "controls", "terrain", "water", "scroll", "book",
         "paired", "solo", "challenge", "safari",
         "tutorial", "ghost", "mother", "roamer", "fish", "pack", "duo",
         "boss", "league", "league-room", "tower-single", "bench", "rocket", "machine", "full-moves", "tm", "tm-reload", "tutor", "grant", "candy",
         "nickname", "metapod", "services", "between", "stop", "twins", "route16", "owners", "rematch", "tower-pair")
LOVE = Path.home() / "Library/Application Support/LOVE"


def verify(args):
    engine = args.engine.resolve(strict=True)
    check_engine(engine)
    previous = None
    if args.upgrade_from:
        with ZipFile(args.upgrade_from) as archive:
            previous = json.loads(archive.read("manifest.json"))["version"]
        if previous == "0.9.0" and not args.reference:
            raise ValueError("Upgrading 0.9.0 requires --reference with v0.9.0 data")
        with ZipFile(args.zip) as archive:
            target = json.loads(archive.read("manifest.json"))["version"]
        if previous == target:
            raise ValueError("Choose a different version for --upgrade-from")
    companions = {}
    for archive in args.with_mod or ():
        with ZipFile(archive) as package:
            mod_id = json.loads(package.read("manifest.json"))["id"]
        if mod_id == "field_rush" or mod_id in companions:
            raise ValueError(f"Duplicate mod ID: {mod_id}")
        companions[mod_id] = str(archive.resolve())
    identity = "rtb-test-" + uuid.uuid4().hex
    temp = LOVE / identity
    keep = args.demo or args.doubles_demo
    suffix = "doubles" if args.doubles_demo else "demo"
    demo = LOVE / ("real-time-combat-firered-" + suffix)
    if temp.exists() or temp.is_symlink() or (keep and (demo.exists() or demo.is_symlink())):
        raise RuntimeError("Refusing to replace an existing profile")
    env = {k: v for k, v in os.environ.items() if not k.startswith(("POKEPORT_", "RTB_"))}
    out = args.out or ROOT / "build" / ("playtest" if args.demo else suffix if keep else "field")
    out = out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    if args.with_mew:
        env["RTB_WITH_MEW"] = "1"
    env.update(POKEPORT_BACKGROUND="1", POKEPORT_IDENTITY=identity, POKEPORT_VERSION=args.game, POKEPORT_SPEED="6",
               RTB_MOD="field_rush", RTB_ZIP=str(args.zip.resolve(strict=True)),
               RTB_DATA=str(args.rescue_team.resolve(strict=True)),
               RTB_PREPARE=str(ROOT / "tests/prepare.lua"),
               RTB_OUT=str(out))

    def launch(name, **extra):
        path = out / (name + ".log")
        with path.open("w") as log:
            run = subprocess.run([args.love.resolve(), engine], env={**env, **extra}, cwd=ROOT,
                                 stdout=log, stderr=subprocess.STDOUT, timeout=1200 if name in ("attacks", "atlas", "moves3d") else 420)
        text = path.read_text(errors="replace")
        if (run.returncode or (name != "import" and "PASS " not in text)
                or any(e in text for e in ("Field preparation:", "Field recovery:", "Moves page:", "hot-path pcall failed", "driver error:",
                                           "field_rush failed:", "[error] [field_rush]", "[field_rush] undeclared", "Combat setup failed", "render.hud:"))):
            raise RuntimeError(f"{name} failed, see {path}\n{text[-600:]}")
        print("PASS", name, flush=True)

    try:
        launch("import", POKEPORT_IMPORT_ROM=str(args.rom.resolve(strict=True)), POKEPORT_IMPORT_ONLY="1")
        cases = ["demo", "continue"] if args.demo else list(args.cases)
        if args.doubles_demo:
            cases = ["doubles-demo", "doubles-continue"]
        if "control" in cases:
            cases.remove("control")
            launch("control", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE="control")
        if previous == "0.9.0":
            launch("legacy", POKEPORT_DRIVER=str(ROOT/"tests/install.lua"), RTB_LEGACY="1",
                   RTB_ZIP=str(args.upgrade_from.resolve(strict=True)),
                   RTB_DATA=str(args.reference.resolve(strict=True)))
            launch("legacy-save", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_LEGACY="1", RTB_CASE="passive")
        direct_upgrade = previous and previous != "0.9.0"
        install = args.upgrade_from if direct_upgrade else args.zip
        launch("install", POKEPORT_DRIVER=str(ROOT/"tests/install.lua"), RTB_ZIP=str(install.resolve()))
        prepare = env["RTB_PREPARE"]
        launch("interrupted", POKEPORT_DRIVER=prepare, RTB_STOP="1")
        launch("resume", POKEPORT_DRIVER=prepare, RTB_RESUME="1")
        cache = temp / "mod_cache/field_rush" / args.game
        (cache / "assets/shiny/001.png").write_bytes(b"truncated")
        (cache / "moves/2.dat").unlink()
        launch("repair", POKEPORT_DRIVER=prepare, RTB_REPAIR="1")
        launch("cached", POKEPORT_DRIVER=prepare, RTB_WARM="1")
        if direct_upgrade:
            launch("save", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE="passive", RTB_WARM="1")
        elif previous:
            launch("upgrade", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE="reload", RTB_WARM="1")
        if args.reference:
            env["RTB_COMPARE"] = str(temp / "summary.json")
            if "win" not in cases:
                cases.insert(0, "win")
        env["RTB_WARM"] = "1"
        if companions:
            launch("companions", POKEPORT_DRIVER=str(ROOT/"tests/install.lua"),
                   RTB_COMPANIONS=json.dumps(companions, ensure_ascii=False))
            env["RTB_EXPECT"] = ",".join(companions)
        if direct_upgrade:
            launch("replace", POKEPORT_DRIVER=str(ROOT/"tests/install.lua"),
                   RTB_PREVIOUS=previous, RTB_TARGET=target)
            launch("upgrade", POKEPORT_DRIVER=str(ROOT/"tests/field.lua"), RTB_CASE="reload")
        for save, reload in (("passive", "reload"), ("tm", "tm-reload")):
            if reload in cases and save not in cases[:cases.index(reload)]:
                cases.insert(cases.index(reload), save)
        failures = []
        for name in cases:
            try:
                driver = "gen3.lua" if name in GEN3_CASES or name in KANTO_FIELDS else "field.lua"
                launch(name, POKEPORT_DRIVER=str(ROOT/"tests"/driver), RTB_CASE=name)
            except (RuntimeError, subprocess.TimeoutExpired) as error:
                if keep or not args.keep_going:
                    raise
                failures.append(name)
                print(error, flush=True)
        if args.reference:
            subprocess.run([sys.executable, ROOT / "tests/compare_import.py", cache,
                            args.reference.resolve(strict=True), env["RTB_COMPARE"]], check=True)
            Path(env["RTB_COMPARE"]).unlink()
            Path(env["RTB_COMPARE"] + ".bodies").unlink()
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
    parser.add_argument("--rescue-team", type=Path, required=True)
    parser.add_argument("--reference", type=Path, help="Compare the generated cache with a private v0.9.0 combat.rtc")
    parser.add_argument("--upgrade-from", type=Path, help="Test replacing a previous RTC ZIP on a FireRed save")
    parser.add_argument("--out", type=Path, help="Folder for test logs and screenshots")
    parser.add_argument("--with-mew", action="store_true", help="Also enable the stock Mew Starter example")
    parser.add_argument("--with-mod", type=Path, action="append", metavar="ZIP",
                        help="Install another release ZIP for gameplay tests (repeatable). Defaults to the compatibility case.")
    parser.add_argument("--keep-going", action="store_true", help="Run remaining cases after a test failure")
    parser.add_argument("--game", choices=("firered", "leafgreen", "ruby", "sapphire", "emerald"), default="firered")
    parser.add_argument("--rom", type=Path, required=True)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--demo", action="store_true", help="Keep a new, separate Route 1 practice profile")
    selection.add_argument("--doubles-demo", action="store_true", help="Keep a separate Route 8 practice profile")

    selection.add_argument("--cases", choices=(*CASES, *GEN3_OPTIONAL, *KANTO_FIELDS, "route-trainer", "forest-trainer", "gym-trainer",
                           "gym-cerulean", "gym-vermilion", "gym-saffron", "gym-celadon", "gym-fuchsia",
                           "gym-cinnabar", "gym-viridian", "league-lorelei", "league-bruno", "league-agatha",
                           "league-lance", "league-champion", "league-rematch"), nargs="+", default=CASES)
    if sys.platform != "darwin":
        parser.error("The temporary profile paths are specific to macOS.")
    args = parser.parse_args()
    if args.with_mod and (args.demo or args.doubles_demo):
        parser.error("Companion tests use disposable profiles only.")
    if args.with_mod and args.cases == CASES:
        args.cases = ["compatibility"]
    if args.upgrade_from and args.game != "firered":
        parser.error("The upgrade save uses FireRed maps.")
    if args.game != "firered":
        if args.cases == CASES:
            args.cases = GEN3_DEFAULTS
        allowed = GEN3_CASES + KANTO_FIELDS if args.game == "leafgreen" else GEN3_CASES
        if args.demo or args.doubles_demo or args.reference or not set(args.cases).issubset(allowed):
            parser.error(f"Use {', '.join(allowed)} for {args.game}. The practice profiles and legacy tests use FireRed maps.")
    verify(args)
