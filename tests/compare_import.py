"""Compare the shared FireRed roster to the private v0.9.0 reference."""
import argparse
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import zlib

from PIL import Image


def library(path):
    parts, images = {}, {}
    with path.open("rb") as source:
        assert source.read(4) == b"RTC1"
        for key, length, digest in json.loads(source.read(int(source.read(8)))):
            data = source.read(length)
            assert sha256(data).hexdigest() == digest
            if key == "library":
                result = json.loads(data)
            elif key.isdecimal():
                parts[int(key)] = json.loads(data)
            else:
                images[key] = data
        for i, group in enumerate(result.pop("parts"), 1):
            result[group].update(parts[i])
    return result, images


def without_nulls(value):
    # The Lua catalog reader maps JSON null to nil.
    if isinstance(value, dict):
        return {k: without_nulls(v) for k, v in value.items() if v is not None}
    if isinstance(value, list):
        return [without_nulls(v) for v in value]
    return value


def compare(cache, reference, summary):
    legacy, assets = library(reference)
    actual = json.loads(summary.read_bytes())
    with Path(str(summary) + ".bodies").open("rb") as data:
        bodies = {str(i): json.loads(line) for i, line in enumerate(data, 1)}
    # The runtime compiler now includes Hoenn and additional techniques
    # for older species. Retain exact comparisons on every original entry.
    for key, value in actual.items():
        old = without_nulls(legacy[key])
        if key in {"moveCosts", "rescueScales", "evolutionParents", "learnsetHistory"}:
            value = {k: value[k] for k in old}
        if key == "learnsetHistory":
            value = {dex: {k: value[dex][k] for k in rows} for dex, rows in old.items()}
        assert old == value, key

    checked = set()

    def image(old, new):
        with Image.open(BytesIO(assets[old])) as expected, Image.open(cache / new) as result:
            assert expected.size == result.size, old
            assert expected.convert("RGBA").tobytes() == result.convert("RGBA").tobytes(), old
        checked.add(old)

    def record(key):
        data = (cache / (key + ".dat")).read_bytes()
        return json.loads(zlib.decompress(data[64:]))["value"]

    # Compare everything the game consumes. The private builder also records
    # offline review notes, intermediate evidence and source provenance.
    fields = ("id", "name", "native_move_id", "category", "move_type", "body_clip", "charge_body_clip",
              "release_events", "field_description", "adaptation", "tuning", "behavior", "presentation",
              "required_effects", "sprite_fit", "rescueTechnique", "trainer_sketch", "inherited_only")
    moves = set()
    for dex, old in legacy["bodies"].items():
        body = bodies[dex]
        rows = record("moves/" + dex)
        # New moves and inheritance from Azurill and Wynaut can retain
        # additional poses. Only allow extra clips used by these new moves.
        original_ids = {clip["id"] for clip in old["clips"]}
        additions = {r.get(field) for key, r in rows["moves"].items() if key not in legacy["moves"]
                     for field in ("body_clip", "charge_body_clip")}
        assert all(c["id"] in original_ids | additions for c in body["clips"]), dex
        body["clips"] = [c for c in body["clips"] if c["id"] in original_ids]
        # The engine JSON writer encodes an empty Lua table as an array.
        for clip in body["clips"]:
            if clip.get("label") == []:
                clip["label"] = {}
        for key in ("species_id", "name", "image", "idle_width", "idle_height", "water_idle", "wake_clip", "clips"):
            assert without_nulls(old.get(key)) == body.get(key), (dex, key)
        pool = [r for r in rows["pool"] if r["key"] in legacy["moves"]]
        assert pool == legacy["fieldMoves"][dex], dex
        assert [m for m in rows["preferred"] if m in legacy["moves"]] == legacy["defaultFieldMoves"][dex], dex
        for name, recipe in rows["moves"].items():
            if name not in legacy["moves"]:
                continue
            moves.add(name)
            original = legacy["moves"][name]
            for field in fields:
                assert without_nulls(original.get(field)) == recipe.get(field), (name, field)
    assert moves == legacy["moves"].keys() and len(moves) == 9716
    for name in assets:
        if name.startswith(("assets/body/", "assets/shiny/")):
            image(name, name)
    for key, old in legacy["effects"].items():
        clip = record("effects/" + str(old["native"]["descriptor_id"]))[key]
        for field in ("id", "kind", "directions", "native", "hold_ticks"):
            assert old.get(field) == clip.get(field), (key, field)
        # Different PNG encoders can produce different file names and bytes.
        image(old["image"], clip["image"])
    assert checked == assets.keys() and len(checked) == 787
    print("PASS native import vs private reference", len(moves), "moves,", len(legacy["effects"]),
          "effects,", len(checked), "pixel-identical sheets")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("cache", "reference", "summary"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    compare(args.cache, args.reference, args.summary)
