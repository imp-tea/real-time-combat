"""Compile the author's combat rules without reading either game or its cache."""
import json
from arena import design, CONTEXTUAL, FX_FIELDS
from arena_templates import FX_KEYS, BEHAVIOR_KEYS
from field import field_rules, base_rules, read, HERE
from inheritance import CAPE_BRINK, TUTOR_DONORS
from move_batches import load_batches, FX_ROLES
from rom import TYPES, ALIASES, SPECIAL, PHYSICAL, SPECIAL_ATTACK, SKETCH_IDS, TUTORS
from shiny import REFERENCES
from sprites import POSTGAME
from hoenn import extend


class Slots(dict):
    """Keep native effect references symbolic until the player's ROM is present."""
    def __contains__(self, key):
        return True

    def __missing__(self, key):
        return {"effect_slots": {f"unk{i}": {"move": key, "slot": i} for i in (0, 2, 4, 6)}}


def export():
    rules = HERE / "rules"
    templates = design(Slots())[0]
    # The arena's 'slot 4 or slot 2' (slot 6 on a second turn) is evaluated
    # with real slot values at import time, not with the symbolic references.
    for template in templates.values():
        ref = template.get("impact")
        if isinstance(ref, dict) and ref["slot"] == 4:
            if ref["move"].endswith("_2ND_TURN"):
                ref["fallback"] = 6
            elif "release" not in template:
                ref["fallback"] = 2
    batches = load_batches()
    tuning, behavior, legacy, descriptions, fx, roster, implemented = field_rules(batches)
    # Preserve explicit null patches as a deletion instruction in Lua.
    def patches(obj):
        if isinstance(obj, dict):
            return {k: patches(v) for k, v in obj.items()}
        return "~delete" if obj is None else obj

    result = dict(base=base_rules(), templates=templates, batches=patches(batches),
                  overrides=patches(dict(tuning=tuning, behavior=behavior, presentation=fx)),
                  legacy=legacy, descriptions=descriptions, starters=dict(roster),
                  implemented=sorted(implemented), postgame=sorted(POSTGAME),
                  types=TYPES, aliases=ALIASES, special=SPECIAL, physical=sorted(PHYSICAL),
                  specialAttack=sorted(SPECIAL_ATTACK), sketch=SKETCH_IDS, tutors=TUTORS,
                  cape=CAPE_BRINK, tutorDonors=TUTOR_DONORS,
                  fxFields=FX_FIELDS, fxKeys=sorted(FX_KEYS), fxRoles=sorted(FX_ROLES),
                  behaviorKeys=sorted(BEHAVIOR_KEYS), contextual=sorted(CONTEXTUAL),
                  loadouts=read(rules / "story-loadouts.json"), shiny=REFERENCES,
                  labels=read(rules / "animation-labels.json"), policy=read(rules / "policy.json"),
                  fit=read(rules / "overrides.json")["overrides"])
    extend(result)
    return json.dumps(result, separators=(",", ":"), ensure_ascii=False, allow_nan=False)
