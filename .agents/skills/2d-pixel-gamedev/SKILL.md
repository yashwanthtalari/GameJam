---
name: 2d-pixel-gamedev
description: >-
  2D pixel game development for ONE MORE DAY (Godot 4.8): drawing pixel art in code
  (chunky blocky rects, limited palettes, dithering), pixel-perfect rendering rules,
  limited-color design, snappy game-feel juice (screen shake, hit-stop, particles),
  parallax layers, and pixel UI. Use whenever the user mentions pixel art, 2D
  minigames, retro style, the mountain trek climb, or wants anything that should
  look like a classic pixel game — even if they only say "make it pixelated".
---

# 2D Pixel Gamedev Skill (`ONE MORE DAY` — Godot 4.8)

Use this skill whenever building or polishing 2D pixel-art content in ONE MORE DAY —
above all the Mountain Trekking hanging-climb minigame (`scripts/trek_minigame.gd`).

## Core Rendering Rules (why pixel art reads as "pixel art")

### 1. One pixel grid, everything snapped to it
Pick a virtual pixel size (e.g. `PIX = 6.0` screen px per art pixel) and snap EVERY
position/size to that grid with `snappedf(v, PIX)`. Mixed sizes look like blurry
vector art, not pixels. Anchoring rule: sprite pivots, hold points and physics
positions all quantize through the same grid.

### 2. Draw with rects, flat colors, zero gradients (mostly)
- Build sprites from `draw_rect` blocks (head/torso/limbs as separate rects). Flat
  fills + a 1px darker outline read instantly at small sizes.
- Sky/background: horizontal **dithered bands** (checkerboard rows at band joins)
  instead of smooth gradients — the classic retro sky. A tiny bit of gradient is
  fine INSIDE one band; never a smooth vertical wash across the whole screen.
- Limit the palette per screen (~12–16 colors). Pick a hue family per area
  (warm rock + cool sky) and derive shades by darkening/lightening, not new hues.

### 3. Silhouette first, detail second
A climber/character must read at 16×24 px: big head, clear torso, readable arms.
Animation sells via **pose changes** (arm swap on grip, leg kick with swing angle),
not micro-motion. If a pose doesn't read in a screenshot thumbnail, simplify it.

### 4. Parallax + dithered depth
Distance layers move at fractional speed (sky clouds 0.25×, far strata 0.5×,
near cliff 1.0×). Dithered fog bands at layer joins hide the seams cheaply.
Clouds = stacked blocky rects with flat bottoms — the pixel cloud.

### 5. Juice that fits the style
- **Confetti/particles**: square pixels with gravity + spin, fade by shrinking.
- **Hit-stop / freeze frames**: 2–4 frames on grip/summit moments.
- **Screen shake**: 2–6px decaying offset on slips and gust warnings; never more.
- **Squash & stretch**: 1–2px scale pops on the climber when gripping.
- Sound beeps sell pixels: short tick blips (pitch-rising on combos).

## Godot 4.8 Implementation Patterns

- Minigame canvas: a `Control` child whose `draw` signal calls your painter every
  frame; call `queue_redraw()` from `_physics_process` only while active.
- Custom `_draw()` via `draw.connect(_draw_scene)` works when the script extends
  `ColorRect` (overlay minigames in this project do exactly that).
- For real pixel-perfect output with textures: import with Filter = Nearest and
  set `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` on sprites.
- HUD/UI text stays vector (readable); only the playfield art is pixel-chunky.

## Validation Checklist (pixel content)

1. Screenshot the minigame windowed (D3D12) at 1280×720 — verify chunky edges,
   no anti-aliased mush, palette reads (≤ ~16 colors), silhouette legible.
2. Confirm snap discipline: no sub-pixel wobble on static elements (holds, ledges).
3. Headless auto-pass path must exist for minigames (tests drive them headless):
   complete instantly, never block on real input.
4. `ui_blocking` released on every exit path (win, descend, Esc) — no soft-locks.
5. Frame metrics: pixel screens should have healthy contrast (std ≥ 18) and no
   black crush; dithered skies must not exceed ~15% of the luminance range.

## Reporting Standard

Report exact pixel grid size, palette size, hold/course counts, and test results
(passed/failed + exit codes). Screenshot filenames for every visual change.
