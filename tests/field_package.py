"""Audit the public ZIP, optionally checking the separate player-built data file."""
import argparse
from collections import Counter
from hashlib import sha256
import json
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
    "manifest.json", "main.lua", "field.lua", "data.lua", "catalog_json.lua", "kernel.lua",
    "stock_foe.lua", "field_formula.lua", "combat_audio_profiles.lua",
    "LICENSE.MD", "NOTICES.md", "INSTALL.md",
    "data_builder/build.py", "data_builder/setup_data.py", "data_builder/Build.cmd",
    "data_builder/Build.command", "data_builder/build.sh", "data_builder/requirements.txt",
}
BUILDER = re.compile(r"data_builder/(?:[a-z_0-9]+[.]py|rules/(?:batches/[a-z0-9-]+/moves|[a-z0-9-]+)[.]json)")


def verify(engine, archive, luajit):
    pack_field.check_engine(engine)
    assert archive.with_suffix(".zip.sha256").read_text().split()[0] == sha256(archive.read_bytes()).hexdigest()
    expected = dict(pack_field.sources(engine))
    with ZipFile(archive) as packed:
        assert packed.testzip() is None
        names = set(packed.namelist())
        assert len(names) == len(packed.namelist()) == len({n.lower() for n in names})
        assert names == set(expected), names ^ set(expected)
        assert REQUIRED <= names, REQUIRED - names
        assert len([n for n in names if n.endswith("/moves.json")]) == 30
        assert not {"library.lua", "LauncherView.lua", "LauncherMods.lua", "RomImporter.lua"} & names
        for name in sorted(names):
            assert name in REQUIRED or BUILDER.fullmatch(name) or re.fullmatch(r"[a-z0-9_]+[.]lua", name), name
            assert not name.startswith("field-") and not packed.getinfo(name).is_dir(), name
            content = packed.read(name).decode("utf-8")
            assert "\x00" not in content and "/Users/" not in content, name
            assert content.replace("\r\n", "\n") == expected[name], name
            if name.endswith(".py"):
                compile(content, name, "exec")
            if name.endswith(".json"):
                json.loads(content)
            if name.endswith((".sh", ".command")):
                assert (packed.getinfo(name).external_attr >> 16) & 0o111, name
        m = json.loads(packed.read("manifest.json"))
        assert m["entry"] in names and m["id"] == "field_rush" and m["api"] == 3
        assert m["game_version"] == pack_field.ENGINE_VERSION and m["games"] == ["firered"]
        assert m["permissions"] == ["engine_internals"] and m["affects_link"]
        assert m["github"] == "imp-tea/real-time-combat"
        assert archive.name == f"{m['id']}-{m['version']}.zip"
        spec, = m["required_imports"]
        assert spec["id"] == "combat" and spec["file"] == "combat.rtc" and spec["verify"] == "mod"
        with tempfile.TemporaryDirectory() as tmp:
            packed.extractall(tmp)
            if luajit:
                subprocess.run([luajit, ROOT / "tests/manifest.lua", engine.resolve(), tmp,
                                *sorted(n for n in names if n.endswith(".lua"))], check=True)
            # A mistaken file choice must leave a previous successful build intact.
            output = Path(tmp) / "combat.rtc"
            output.write_bytes(b"old data")
            rejected = subprocess.run([sys.executable, Path(tmp) / "data_builder/build.py",
                                       "--firered", output, "--rescue-team", output, "--output", output],
                                      capture_output=True, text=True)
            assert rejected.returncode != 0 and "FireRed" in rejected.stderr and output.read_bytes() == b"old data"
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
