---
name: 3d-world-dev
description: >-
  3D world building for ONE MORE DAY (Godot 4.8, low-poly): room layout and
  alignment discipline (grid-snapped placement, wall/floor/door alignment,
  sightlines, camera clearance), collision correctness, lighting per space,
  and environmental storytelling (lived-in props that imply story). Use
  whenever the user mentions rooms, interiors, alignment, making spaces look
  right, or wants the world to feel like a story — even if they only say
  "fix the rooms" or "make it feel alive".
---

# 3D World Dev Skill (`ONE MORE DAY` — Godot 4.8, low-poly)

Use this skill whenever laying out, aligning, or dressing 3D spaces in ONE MORE
DAY: the starter apartment, the downtown loft, modular building interiors, the
coworking space, café, and the street itself.

## Alignment Discipline (rooms that look correct)

### 1. One grid, snapped placements
All furniture/structure positions snap to a **0.25 m grid** (positions) and
multiples of 15° (rotations). Off-grid floating/intersecting props are the #1
"looks wrong" smell. Wall-adjacent furniture sits flush (gap ≤ 0.05 m), never
half-buried in a wall or floating 20 cm off it.

### 2. Walls, floor, openings must agree
- Floor slab extends **past** wall outer faces (no gap line at the skirting).
- Door gaps in walls align exactly with doorway colliders; the walkable path
  through a door is collider-free for its full width (test by walking it).
- Windows sit INSIDE wall thickness; frames flush both sides; light spill
  direction matches the sun azimuth (no light through solid wall).
- Ceiling/floor colliders match visuals to ±0.05 m — feet never clip through
  skirting, heads never poke through beams.

### 3. Furniture obeys walking lines
Every room keeps a **0.8 m clear walking lane** from door to each interactable
(laptop, desk, bed). Props never block the lane; reachability is part of
placement, not an afterthought (interactables need ~1.2 m approach space).
Anchor big pieces to walls (bed headboard to wall, desk against window/wall),
let small props orbit anchors, never the path.

### 4. Camera clearance inside rooms
Interior cameras are clamped (room mode) — verify the player at every
interactable still sees the room: no prop may enter the camera frustum as a
giant blurred blocker. Tall wardrobes/bookshelves stay OUT of the default
camera swing arc behind the player spawn and door entries.

### 5. Colliders mirror visuals
Every solid-looking prop gets a collider matching its visual footprint
(±0.1 m). Invisible walls only at world bounds. Characters (player + NPCs)
must never be able to phase, stand inside, or get stuck on furniture —
regression-test with the agentic playtester after any room change.

## Environmental Storytelling (the world feels like a story)

- **Lived-in beats**: every room gets 2–3 story props that imply who lives here
  and what happened: move-in boxes + tape (new arrival), a whiteboard with
  goals (ambition), framed photo (people left behind), plant (tended hope),
  kettle + mug (morning routine), exercise mat (self-improvement arc).
- **Progression made visible**: story props CHANGE with flags — e.g. whiteboard
  gains checked goals after milestones, certificate appears after first
  customer, trek flag photo after a summit. Static dressing is set dressing;
  reactive dressing is storytelling.
- **Wayfinding dressing**: signs, arrows, worn paths and lighting pools guide
  the eye/screen story without UI. A warm desk lamp at night = "work happens
  here"; a dark room with a single streetlamp = the long walk home.
- **One light story per space**: each room has a dominant motivated light
  (window sun, desk lamp, café pendant). Secondary fills stay subtle so the
  eye reads the intent. Dusk interiors must stay readable (ambient floor ≥ 0.45).

## Validation Checklist

1. Windowed screenshot every changed room at 1280×720 (spawn view + each
   interactable view) — check grid alignment, flush walls, sightlines.
2. Walk every door→interactable lane in tests (agentic tester covers streets;
   add room probes when lanes change).
3. `InteriorContainer.get_child_count() <= 1` invariant intact; level hidden
   indoors; clean unload on return (existing invariants, don't break).
4. Frame metrics: interior mean luminance 90–180, crush < 5%, no clipped
   highlights > 5%.
5. Headless suites green (systems/e2e/expansion/agentic) after any room edit.

## Reporting Standard

Report exact coordinates changed per prop, before/after screenshots by name,
and test counts with exit codes.
