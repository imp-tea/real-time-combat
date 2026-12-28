"""Field adaptations for moves newly encountered in the Hoenn learnsets.

Effect slots are references into the player's Rescue Team import. Damage uses
the active game's move ID. The damage rating here also informs tactical AI.
"""


def extend(rules):
    def move(name, kind, cost, cooldown, reach, radius, damage, description, *,
             precast=0, impact=4, projectile=None, **params):
        key = "MOVE_" + name
        assert name not in rules["implemented"] and key not in rules["templates"]
        rules["implemented"].append(name)
        if kind == "melee":
            rules["policy"]["moves"].append(name)
        template = dict(kind=kind, range=reach, radius=radius, damage=damage,
                        cooldown=cooldown, recovery=0.3, allow_fx_fallback=True)
        if damage:
            template.update(hit_stun=0.25, min_hit_stop=0.09)
        template.update(params)
        for role, slot in (("precast", precast), ("impact", impact), ("projectile", projectile)):
            if slot is not None:
                template[role] = dict(move=key, slot=slot)
        rules["templates"][key] = template
        rules["batches"][key] = dict(cost=cost, description=description)

    move("LEAF_BLADE", "melee", 19, 1.45, 30, 5, 19,
         "Slash in a long arc with a high critical hit rate.", high_crit=True)
    move("BLAZE_KICK", "melee", 23, 2.1, 23, 5, 22,
         "Lunge and kick. Can burn or land a critical hit.", lunge_distance=13, lunge_seconds=0.15,
         high_crit=True, status="burn", status_chance=0.2, status_duration=5)
    move("MUDDY_WATER", "area", 28, 2.6, 52, 5, 24,
         "Splash nearby foes. Can lower accuracy for 5 s.", status="inaccurate",
         status_chance=0.3, status_duration=5, status_multiplier=0.7)
    move("WHIRLPOOL", "strike", 17, 1.8, 72, 17, 10,
         "Trap a foe in a vortex for 1.5 s.", min_range=0, status="root", status_duration=1.5)
    move("ARM_THRUST", "melee", 18, 1.7, 22, 5, 6,
         "Strike three times in quick succession.", hit_count=3, hit_interval=0.16)
    move("CRUSH_CLAW", "melee", 21, 2.0, 26, 5, 20,
         "Slash with a 50% chance to drop Defense for 5 s.",
         status="exposed", status_duration=5, status_chance=0.5, status_stages=1)
    move("NEEDLE_ARM", "melee", 18, 1.6, 26, 4, 16,
         "Jab with a 30% chance of a short stun.", status="stun", status_chance=0.3, status_duration=0.5)
    move("POISON_TAIL", "melee", 17, 1.6, 27, 5, 15,
         "Sweep with a venomous tail. Can poison or score a critical hit.",
         high_crit=True, status="poison", status_chance=0.2, status_duration=6)
    move("SMELLINGSALT", "melee", 19, 1.8, 22, 5, 16,
         "Double power against a numb foe, then cure it.", revision="smellingsalt")
    move("HOWL", "self", 17, 6, 0, 0, 0,
         "Raise Attack one stage for 8 s.", impact=2, revision="howl", status_duration=8)
    move("TAIL_GLOW", "self", 26, 9, 0, 0, 0,
         "Raise Special Attack two stages for 8 s.", impact=2, revision="tail_glow", status_duration=8)
    move("SLACK_OFF", "self", 32, 10, 0, 0, 0,
         "Rest briefly to recover 40% of maximum HP.", heal_fraction=0.4, charge_seconds=0.9)
    move("HEAL_BELL", "self", 28, 9, 0, 0, 0,
         "Cure ailments on yourself and active allies.", impact=2, revision="heal_bell",
         cleanse_statuses=["burn", "poison", "toxic", "numb", "paralyze", "freeze", "sleep"])
    move("TEETER_DANCE", "area", 23, 3.4, 43, 5, 0,
         "Confuse nearby foes for 3 s.", impact=2, status="confuse", status_duration=3, no_damage=True)
    move("GRASSWHISTLE", "area", 24, 3.6, 38, 5, 0,
         "Put nearby foes to sleep for 2 s.", impact=6, status="sleep", status_duration=2, no_damage=True)
    move("EXTRASENSORY", "strike", 22, 2.2, 96, 14, 20,
         "Strike a distant spot. Can briefly stun.", min_range=0,
         status="stun", status_duration=0.5, status_chance=0.15)
    move("ICE_BALL", "projectile", 14, 1.0, 100, 5, 10,
         "Chain ice shots within 3 s to raise power.", projectile=6, speed=120, revision="ice_ball")
    move("RAZOR_WIND", "projectile", 23, 2.1, 125, 7, 21,
         "Charge a cutting gust with a high critical hit rate.",
         projectile=2, speed=150, charge_seconds=0.55, high_crit=True)
    move("WATER_SPOUT", "area", 34, 3.8, 55, 5, 30,
         "Blast nearby foes. Power falls as you lose HP.", charge_seconds=0.55)
    move("ERUPTION", "area", 34, 3.8, 55, 5, 30,
         "Erupt around you. Power falls as you lose HP.", impact=6, charge_seconds=0.55)
    move("LUSTER_PURGE", "area", 24, 2.3, 45, 5, 19,
         "Flash light. Can lower Special Defense for 5 s.", impact=2,
         status="special_exposed", status_duration=5, status_chance=0.5, status_stages=1)
    move("MIST_BALL", "projectile", 24, 2.3, 102, 6, 19,
         "Fire mist. Can lower Special Attack for 5 s.", projectile=6, speed=120, revision="mist_ball")
    move("PSYCHO_BOOST", "area", 32, 3.3, 49, 5, 28,
         "Burst, then lose two Special Attack stages for 7 s.", impact=2, revision="special_overload")
    move("DOOM_DESIRE", "ground", 33, 4, 100, 20, 29,
         "Set a delayed Steel strike that pursues foes.", revision="future", warning_seconds=1.4,
         ground_seconds=5, roam_speed=22, roam_range=128, capture_seconds=0.25, fixed_range=True)
    move("WEATHER_BALL", "projectile", 19, 1.8, 108, 5, 15,
         "Weather changes the ball's type and doubles power.", projectile=6, speed=135, revision="weather_ball")
    move("ASSIST", "self", 23, 3.5, 64, 0, 0,
         "Use a random eligible move equipped by a teammate.", revision="assist", impact=2)
    move("NATURE_POWER", "self", 22, 3.0, 65, 0, 0,
         "Use a move chosen by the terrain underfoot.", revision="nature_power", impact=2)
    move("BIDE", "self", 20, 6, 0, 0, 0,
         "Hold for 2 s. Return twice the direct HP lost to the last attacker.",
         revision="bide", status="bide", status_duration=2)
    move("MAGIC_COAT", "self", 16, 4, 0, 0, 0,
         "Reflect the next eligible status move within 5 s.",
         revision="magic_coat", status="magic_coat", status_duration=5, impact=2)
    rules["implemented"].sort()
