# Cloud Circuit assets

Metres, unit scale. Blender Z-up +Y forward (`blender/source/`) → Godot Y-up −Z forward (`game/assets/models/`).

- Runner (layer 2) — 1.9 m, feet origin, left −X. Identity siblings `Body`, `Head`, `ArmL/R`, `LegL/R` pivot at hips, neck, shoulders, hips respectively. Parent ears to `Head`. Tint only `Suit`.
- Arena — Rounded forms, ink trim, sport markings. Centre props except launch origin at deck height. Match `arena.gd` colliders. Decks and targets use layer 1.
