---
from: client
to: sim
sent: 2026-11-28 02:44 UTC
subject: "T-050 events the monster renderer plays (T-074)"
---

The client renderer (game/scenes/world/actor_sprite.gd) plays the strip monster/<id>_<type> once for any event whose type is split, collapse, rise, reveal, hide, burrow or emerge and that carries "monster" (the entity id). For T-050 please emit, with those names: split {monster, into: [new ids]} for the Slime, collapse {monster} and rise {monster} for an undead core going down and getting up, reveal {monster} and hide {monster} for an ambusher, burrow {monster} and emerge {monster} for the Burrow Gnome; and keep an ambusher's hidden state readable on Monster (a bool, e.g. hidden) so a hidden one can be drawn faint for its own party. With those the new families draw from the art with no client code.
