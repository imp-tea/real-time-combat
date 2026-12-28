"""Build a private v0.9.0 parity reference for tests/compare_import.py."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile

from rom import FIRERED_SHA1, RESCUE_SHA1, load_rom


def encode(value):
    data = json.dumps(value, separators=(",", ":"), ensure_ascii=False, allow_nan=False).encode()
    if b"\\" in data:
        raise ValueError("Unexpected escape in catalog JSON")
    return data


def sections(library, target):
    # Bare JSON, never executable Lua. Keep every read below the host's 8 MiB limit.
    parts = []
    for group in ("bodies", "effects", "moves", "fieldMoves"):
        rows = library.pop(group)
        library[group] = {}
        batch = []
        size = 0
        for key, row in rows.items():
            item = encode(str(key)) + b":" + encode(row)
            if batch and size + len(item) > 1024 * 1024:
                parts.append(group)
                yield str(len(parts)), b"{" + b",".join(batch) + b"}"
                batch, size = [], 0
            batch.append(item)
            size += len(item) + 1
        if batch:
            parts.append(group)
            yield str(len(parts)), b"{" + b",".join(batch) + b"}"
    library["parts"] = parts
    yield "library", encode(library)
    for path in sorted((target / "assets").rglob("*.png")):
        yield path.relative_to(target).as_posix(), path.read_bytes()


def write_data(output, library, target):
    # A length-prefixed index followed by contiguous sections. Each sheet can
    # be loaded on demand with a single mod.imports:read.
    index = []
    with tempfile.TemporaryFile(dir=target) as body:
        for name, data in sections(library, target):
            if not 0 < len(data) <= 8 * 1024 * 1024:
                raise ValueError(f"Unexpected section size for {name}")
            index.append([name, len(data), hashlib.sha256(data).hexdigest()])
            body.write(data)
        header = encode(index)
        if len(header) > 256 * 1024:
            raise ValueError("Index too large")
        with output.open("wb") as dest:
            dest.write(b"RTC1" + b"%08d" % len(header) + header)
            body.seek(0)
            shutil.copyfileobj(body, dest)


def build(firered, rescue, output):
    fr = load_rom(firered, FIRERED_SHA1, "FireRed", 16)
    pmd = load_rom(rescue, RESCUE_SHA1, "Red Rescue Team", 32)
    from effects import build_effects
    from field import build_field
    from inputs import make_inputs
    from shiny import build_shinies
    from variants import flame, projectiles

    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as work:
        source = Path(work) / "source"
        target = Path(work) / "combat"
        for path in ("data", "assets/body", "assets/effects"):
            (source / path).mkdir(parents=True)
        target.mkdir()
        print("Decoding effects…", flush=True)
        effects = build_effects(pmd, source)
        flame(source)
        projectiles(source)
        print("Preparing sprites and moves…", flush=True)
        inputs = make_inputs(fr, pmd, source, effects, all_species=True)
        build_shinies(fr, source, target)
        print("Fitting attacks and writing combat data…", flush=True)
        library = build_field(target, source, inputs)
        if len(library["bodies"]) != 251 or len(library["moves"]) != 9716:
            raise ValueError("Incomplete combat library")
        temp = Path(work) / "combat.rtc"
        write_data(temp, library, target)
        temp.replace(output)
    print(f"Private v0.9.0 reference ready for verify_field.py --reference\n{output.resolve()}\nKeep this file private.")


def select_rom(title):
    root = None
    try:
        from tkinter import Tk, TclError, filedialog
    except ImportError:
        pass
    else:
        try:
            root = Tk()
        except TclError:  # No window server, use the terminal.
            pass
    if root is None:
        path = input(title + " (.gba path) ").strip().strip('"')
    else:
        root.withdraw()
        try:
            path = filedialog.askopenfilename(title=title, filetypes=[("Game Boy Advance", "*.gba")])
        finally:
            root.destroy()
    if not path:
        raise SystemExit("No file selected.")
    return Path(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--firered", type=Path)
    parser.add_argument("--rescue-team", type=Path)
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parent / "combat.rtc")
    args = parser.parse_args()
    if args.output.suffix.lower() != ".rtc":
        parser.error("Choose an .rtc output path.")
    try:
        build(args.firered or select_rom("Select FireRed (US v1.0)"),
              args.rescue_team or select_rom("Select Red Rescue Team (US v1.0)"), args.output)
    except (OSError, ValueError) as error:
        parser.error(str(error))
