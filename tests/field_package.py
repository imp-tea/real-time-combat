"""Audit the public ZIP, optionally checking the developer parity reference."""
import argparse
from collections import Counter
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pack_field

ROOT = pack_field.ROOT
REQUIRED = {
    "manifest.json", "main.lua", "battle_adapter.lua", "encounter_policy.lua", "battle_items.lua",
    "data.lua", "catalog_json.lua", "kernel.lua", "compatibility.lua", "papermon.lua", "papermon_depth.lua", "papermon_flames.lua",
    "papermon_scene.lua", "papermon_arena.lua",
    "stock_foe.lua", "field_formula.lua", "combat_audio_profiles.lua",
    "LICENSE.MD", "NOTICES.md", "INSTALL.md",
    "rules.json", "import/cache.lua", "import/rom.lua", "import/bodies.lua",
    "import/shiny.lua", "import/recipes.lua", "import/effects.lua", "import/variants.lua",
    "import/encode.lua", "import/fitting.lua", "import/compile_moves.lua", "portrait_pixels.lua",
    "move_art.lua", "rally_moves.lua", "recovery_moves.lua", "guard_moves.lua",
    "discipline_moves.lua", "pressure_moves.lua", "allure_moves.lua", "feint_moves.lua", "veil_moves.lua",
}


def verify(engine, archive, luajit):
    pack_field.check_engine(engine)
    digest = sha256(archive.read_bytes()).hexdigest()
    assert archive.with_suffix(".zip.sha256").read_text().split() == [digest, archive.name]
    expected = dict(pack_field.sources(engine))
    with ZipFile(archive) as packed:
        assert packed.testzip() is None
        names = set(packed.namelist())
        assert len(names) == len(packed.namelist()) == len({n.lower() for n in names})
        assert names == set(expected), names ^ set(expected)
        assert REQUIRED <= names, REQUIRED - names
        rules = json.loads(packed.read("rules.json"))
        assert len(rules["batches"]) > 250 and len(rules["labels"]) == 151
        assert b"\\" not in packed.read("rules.json")
        assert not {"library.lua", "LauncherView.lua", "LauncherMods.lua", "RomImporter.lua"} & names
        for name in sorted(names):
            assert name in REQUIRED or re.fullmatch(r"[a-z0-9_]+[.]lua", name), name
            assert not name.startswith("field-") and not packed.getinfo(name).is_dir(), name
            content = packed.read(name).decode("utf-8")
            assert "\x00" not in content and "/Users/" not in content, name
            assert content.replace("\r\n", "\n") == expected[name], name
            if name.endswith(".json"):
                json.loads(content)
            assert not (packed.getinfo(name).external_attr >> 16) & 0o111, name
        m = json.loads(packed.read("manifest.json"))
        assert m["entry"] in names and m["id"] == "field_rush" and m["api"] == 3
        assert m["game_version"] == pack_field.ENGINE_VERSION and m["games"] == ["firered", "leafgreen", "ruby", "sapphire", "emerald"]
        assert m["permissions"] == ["engine_internals"] and m["affects_link"]
        assert m["github"] == "imp-tea/real-time-combat"
        assert m["name"] == "Real Time Combat"
        assert archive.name == f"real-time-combat-{m['version']}.zip"
        spec, = m["required_imports"]
        assert spec["id"] == "pmd" and spec["file"] == "pmd.gba" and "verify" not in spec
        assert spec["size"] == 33554432 and spec["extensions"] == [".gba"]
        assert spec["md5"] == "2100cf6f17e12cd34f1513647dfa506b"
        with tempfile.TemporaryDirectory() as folder:
            tmp = Path(folder).resolve() / m["id"]
            packed.extractall(tmp)
            if luajit:
                # Test the installable layout, including generated code and rules.
                # Modkit starts LuaJIT with the engine checkout as its cwd.
                env = dict(os.environ, MODKIT_LUAJIT=str(luajit.resolve() if luajit.is_file() else luajit))
                for command in (["validate", tmp, "--strict"], ["lint", tmp], ["gen3check", tmp, "--strict"]):
                    subprocess.run([sys.executable, "tools/modkit.py", *command],
                                   cwd=engine, env=env, check=True)
                subprocess.run([luajit, ROOT / "tests/manifest.lua", engine.resolve(), tmp, archive.name,
                                *sorted(n for n in names if n.endswith(".lua"))], check=True)
                subprocess.run([luajit, ROOT / "tests/import_cache.lua", tmp, engine.resolve()], check=True)
        print("PASS public ZIP", len(names), "source and documentation files")


def verify_data(path, reference):
    with path.open("rb") as file:
        assert file.read(4) == b"RTC1"
        length = int(file.read(8))
        assert 0 < length <= 256 * 1024
        index = json.loads(file.read(length))
        names = {row[0] for row in index}
        assert len(names) == len(index)
        images = set()
        sizes = {}
        for name, size, digest in index:
            assert 0 < size <= 8 * 1024 * 1024
            data = file.read(size)
            assert sha256(data).hexdigest() == digest, name
            if name == "library":
                library = json.loads(data)
            elif name.isdecimal():
                sizes[name] = len(json.loads(data))
            else:
                assert re.fullmatch(r"assets/(?:(?:body|shiny|effects)/[\w-]+|single-(?:pin|seed))[.]png", name), name
                assert data.startswith(b"\x89PNG\r\n\x1a\n"), name
                if reference:
                    assert data == (reference / name).read_bytes(), name
                images.add(name)
        assert not file.read(1)
    assert len(images) == 787 and len(sizes) == len(library["parts"])
    counts = Counter()
    for i, group in enumerate(library["parts"], 1):
        counts[group] += sizes[str(i)]
    assert counts == {"moves": 9716, "bodies": 251, "effects": 240, "fieldMoves": 251}, counts
    assert len(library["scales"]) == 151 and len(library["rescueScales"]) == 100
    print("PASS private data", dict(counts), len(images), "images")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, default=ROOT / ".local/engine")
    parser.add_argument("--zip", type=Path, default=pack_field.OUTPUT)
    parser.add_argument("--luajit", type=Path, help="Validate the manifest with the engine and compile all Lua files")
    parser.add_argument("--data", type=Path, help="Also audit a generated combat.rtc")
    parser.add_argument("--assets", type=Path, help="Compare all generated sheets with a local Kanto Rush library")
    args = parser.parse_args()
    if args.assets and not args.data:
        parser.error("--assets requires --data")
    verify(args.engine, args.zip, args.luajit)
    if args.data:
        verify_data(args.data, args.assets)
