"""Package the public Real Time Combat mod. No game files or generated inputs."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent
# These revisions supply the same stock opponent constructor.
ENGINE_REVISIONS = {
    "0.4.20": "ed201a9c35ca04aea5cc5cbd255173ede3058e1c",
    "0.4.21": "771e78ace83c56de49dad7b1cf83ac0a7b48d9b0",
    "0.4.24": "1c2f7b1c17af802ce37d51e10f789d7f26ee4c3d",
    "0.4.26": "82a1fdfc39206cb93d0c5e37783bca037eccbe98",
}
ENGINE_VERSION = ">=0.4.20 <0.5.0"
MANIFEST = json.loads((ROOT / "field_rush/manifest.json").read_text(encoding="utf-8"))
# Keep the original manifest ID for launcher updates, saves and ROM imports.
OUTPUT = ROOT / "build" / f"real-time-combat-{MANIFEST['version']}.zip"
KERNEL = ("combat_shapes", "behaviors", "sim", "poses", "combat_feedback")


def check_engine(engine):
    def git(*args):
        return subprocess.check_output(["git", "-C", engine, *args], text=True).strip()

    if git("rev-parse", "HEAD") not in ENGINE_REVISIONS.values() or git("status", "--porcelain"):
        raise RuntimeError(f"Expected a clean gen1recomp checkout at a pinned revision ({', '.join(ENGINE_REVISIONS)})")


def stock_foe(engine):
    # The bridge normally constructs foes after the fade, too late for a field encounter.
    code = (engine / "src/core/game3/battle/init.lua").read_text(encoding="utf-8")
    start = code.index("local function foe_mon_from(")
    end = code.index("\nend\n", start) + 5
    return ('local Damage=require("src.core.game3.battle.damage")\n'
            'local BattleProfile=require("src.core.game3.battle.profile")\n'
            + code[start:end] + 'return foe_mon_from\n')


def kernel():
    lines = ['local modules = {["data.species_scales"] = {}}',
             'local function require(id) return assert(modules[id], id) end']
    for name in KERNEL:
        source = (ROOT / "combat/kernel" / (name + ".lua")).read_text(encoding="utf-8")
        lines.extend([f'modules["{name}"] = (function()', source, "end)()"])
    return "\n".join(lines) + "\nreturn modules\n"


def sources(engine):
    yield "kernel.lua", kernel()
    yield "stock_foe.lua", stock_foe(engine)
    for folder in ("field_rush", "combat"):
        for path in sorted((ROOT / folder).glob("*.lua")):
            yield path.name, path.read_text(encoding="utf-8")
    yield "manifest.json", (ROOT / "field_rush/manifest.json").read_text(encoding="utf-8")
    for name in ("LICENSE.MD", "INSTALL.md", "NOTICES.md"):
        yield name, (ROOT / name).read_text(encoding="utf-8")
    sys.path.insert(0, str(ROOT / "data_builder"))
    try:
        from export_rules import export
        yield "rules.json", export()
    finally:
        sys.path.pop(0)
    for path in sorted((ROOT / "field_rush/import").glob("*.lua")):
        yield "import/" + path.name, path.read_text(encoding="utf-8")


def package(engine, output=OUTPUT):
    check_engine(engine)
    if MANIFEST["game_version"] != ENGINE_VERSION:
        raise ValueError("Check the manifest against the pinned engine")
    output.parent.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as folder:
        temp = Path(folder) / output.name
        with ZipFile(temp, "w", compression=ZIP_DEFLATED) as archive:
            for name, source in sources(engine):
                if name in archive.NameToInfo:
                    raise ValueError(f"Duplicate archive entry {name}")
                info = ZipInfo(name)  # Fixed timestamp and modes for repeatable builds.
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, source.encode(), compress_type=ZIP_DEFLATED, compresslevel=9)
        os.replace(temp, output)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_suffix(".zip.sha256").write_text(f"{digest}  {output.name}\n", encoding="ascii")
    print(f"Built {output} ({output.stat().st_size:,} bytes)\nSHA-256 {digest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, default=ROOT / ".local/engine")
    parser.add_argument("--release", action="store_true", help="Write the public ZIP and checksum in dist/")
    args = parser.parse_args()
    package(args.engine, ROOT / "dist" / OUTPUT.name if args.release else OUTPUT)
