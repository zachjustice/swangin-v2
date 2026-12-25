# Cloud Circuit assets

Use metres and unit scale. Godot is Y-up, −Z forward. Blender is Z-up, +Y forward. Keep editable scenes in `blender/source/` and Y-up GLBs in `game/assets/models/`.

- **Runner** — 1.9 m tall, origin at feet, left along −X. At rest, `Body`, `Head`, `ArmL/R` and `LegL/R` are siblings with identity rotations. Pivot at hips, neck, shoulders and hips respectively. Parent both ears to `Head`. Tint only `Suit`.
- **Arena** — Use rounded forms, ink trim and sport markings. Set the launch origin at deck height and centre other props. Match the colliders in `arena.gd`. Decks and targets use layer 1, runners layer 2.
