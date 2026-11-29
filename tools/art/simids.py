"""The simulation's names for the bosses the art draws (C7: game/data/monsters.json and lords.json).

The boss classes keep the short ids they were drawn under (fx strips, contact sheets and the sound prefixes
use them), but every boss strip the game looks up is written as boss/<sim id>_<sim move> and every effect map
key as boss:<sim id>:<sim move>, because the client finds a warden's strip and effect by the monster's kind and
the move its rotation names (scenes/world/actor_sprite.gd, fx_book.gd). One drawn animation may stand for
several moves (Ser Halrec kneels the same way for his Oath in each phase; Grusk throws the same floe far and at
a mark).

Moves the simulation has not written yet follow the boss note's own names in snake case, as Ser Halrec's,
Grusk's, Ferrun's and the Foreman's did when they arrived (Rapier Thrusts -> rapier_thrusts).
"""

from __future__ import annotations

# art id -> (sim id, {drawn animation: [sim moves it is written as]}); an animation not listed keeps its name.
BOSSES: dict[str, tuple[str, dict[str, list[str]]]] = {
    "halrec": ("ser_halrec", {"cut": ["oathblade_cut"], "lunge": ["perjury_lunge"],
                              "oath": ["oath_1", "oath_2", "oath_3"]}),
    "grusk": ("grusk", {"sweep": ["club_sweep"], "breath": ["rime_breath"], "floe_toss": ["floe_far", "floe_marked"]}),
    "ferrun": ("ferrun", {"hammer": ["rivet_hammer"], "volley": ["rivet_volley"], "verdict": ["anvil_verdict"],
                          "lodestar": ["lodestar_hammer"], "leap": ["to_anvil"]}),
    "foreman": ("the_foreman", {}),
    "veyran": ("duke_veyran", {"thrusts": ["rapier_thrusts"], "feast": ["feast", "blood_thralls"]}),
    "hollowmaw": ("old_hollowmaw", {}),
    "morrowgrim": ("morrowgrim", {"shroud": ["shroud_of_doubt"]}),
}


def sim_id(art_id: str) -> str:
    return BOSSES.get(art_id, (art_id, {}))[0]


def moves(art_id: str, anim: str) -> list[str]:
    """The names one drawn animation is written under."""
    return BOSSES.get(art_id, (art_id, {}))[1].get(anim, [anim])


def first(art_id: str, anim: str) -> str:
    return moves(art_id, anim)[0]


def rename_map_keys(mapping: dict) -> dict:
    """Effect map keys boss:<art id>:<move> written as boss:<sim id>:<sim move> (one entry per sim move)."""
    out: dict = {}
    for key, entry in mapping.items():
        parts = key.split(":")
        if len(parts) == 3 and parts[0] == "boss" and parts[1] in BOSSES:
            for mv in moves(parts[1], parts[2]):
                out[f"boss:{sim_id(parts[1])}:{mv}"] = entry
        else:
            out[key] = entry
    return dict(sorted(out.items()))
