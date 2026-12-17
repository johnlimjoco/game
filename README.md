# Hunt (working title)

Stylized co-op monster hunting game. Godot 4, Mac + PC, 1–4 players over Steam.

## Layout
- `scenes/` — arenas, hunters, monsters, ui
- `scripts/` — hunter, monster, combat (hitboxes, damage, part breaks), network, core
- `shaders/` — toon/ramp shading, fog, sky
- `assets/` — models, textures, audio, vfx (CC0 packs: Quaternius, Kenney; animations: Mixamo)
- `tools/blender/` — Blender Python scripts that generate low-poly props and terrain
- `addons/` — GodotSteam and other plugins

## Architecture notes
- Host-based co-op: host simulates monsters (AI, HP, parts, stagger); each player owns their own hunter and reports hits.
- Every feature is built networked from the start, even when testing solo.
