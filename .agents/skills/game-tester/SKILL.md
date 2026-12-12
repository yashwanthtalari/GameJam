---
name: game-tester
description: >-
  Comprehensive autonomous game-testing skill for ONE MORE DAY (Godot 4.8 GDScript 3D).
  Covers physics navigation, collision/stuck detection, UI viewport/modal audits,
  quest graph & soft-lock fuzzing, Among Us & Hub minigame testing, stock market economy
  conservation, interior streaming invariants, performance profiling, and live D3D12 checks.
---

# Game Tester Skill (`ONE MORE DAY` — Godot 4.8)

Use this skill whenever testing, auditing, fuzzing, or verifying gameplay, UI, physics, progression, or performance in `ONE MORE DAY`.

## Core Testing Capabilities

### 1. Autonomous Agentic Playtesting (`agentic_tester.gd`)
Run the autonomous playtester that drives the real `CharacterBody3D` player with steering + stuck-avoidance, verifies UI bounds, camera clearances, rooftop boundaries, interior streaming invariants, Among Us choice micro-tasks, `MinigameHub`, Stock Exchange math, and writes `agentic_test_report.md`:
```powershell
$godot = "C:\Users\Yashwanth Talari\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path "c:\Users\Yashwanth Talari\Desktop\Game\game" --script res://tests/agentic_tester.gd
```

### 2. Full Regression & Feature Suites
Run all regression suites and treat ANY non-zero exit code, `FAIL:`, `SCRIPT ERROR:`, or `Parse Error:` as a blocker:
```powershell
& $godot --headless --path "c:\Users\Yashwanth Talari\Desktop\Game\game" --script res://tests/test_expansion.gd
& $godot --headless --path "c:\Users\Yashwanth Talari\Desktop\Game\game" --script res://tests/test_e2e.gd
& $godot --headless --path "c:\Users\Yashwanth Talari\Desktop\Game\game" --script res://tests/test_systems.gd
```

### 3. Live Windowed D3D12 Visual Audit
When verifying shaders, 3D lighting, camera angles, 9-slice Kenney UI scaling, or animations, always capture real D3D12 frames using windowed `Godot_v4.8-stable_win64_console.exe` (without `--headless`) and visually inspect rendered PNGs directly with `read_file`.

## Required Game-Testing Checklist & Invariants

1. **Spatial Physics & Stuck-Free Navigation**
   - Verify `Player` stands cleanly on floor colliders (`layer = 1`) in Level 1 Room, Level 1 Street, Level 2 Loft (`Bed` foot/front reachability), Downtown Street, Modular Interior Floors, and Apex Tower Rooftop (`y >= 26.0`).
   - Walk toward objectives and confirm doorway transitions (`Q`), safety railings on Rooftop (`INTERIOR_LAYER = 2`), and zero floor drop-throughs.
2. **Camera & Visibility Invariants**
   - Assert `SpringArm3D` / `Camera3D` remains `> 1.4m` clear of the player outdoors (never clipped inside player hair/head) and `camera.fov == 78.0` / unobstructed during `panorama_mode`.
   - Assert 3D `Label3D` badges hide when `GameState.ui_blocking == true` or `panorama_mode == true`.
3. **UI Viewport & Modal Isolation**
   - At `1280x720`, confirm all `DialogueBox` choice buttons fit strictly within `0..720` vertical viewport.
   - Confirm `prompt_panel`, `compass_panel`, and `top_margin` hide automatically behind fullscreen modals (`MinigameHub`, `AmongUsTasks`, `StockExchangeUI`, `BuildingMenu`, `Pause`, `Journal`).
4. **Quest Progression, Unlock Gating & Anti-Soft-Lock**
   - Test pre-unlock rejection messages (`PracticeDesk`, `Maya`, `PrototypeDesk`, `Customer`, `Horizon Stock Exchange` before Stage 3, `Apex Floor 3` before Stage 4).
   - Verify Level 1 → Level 2 → Stages 1..4 compound XP/leveling and save/load persistence.
   - Confirm exactly **1** building has `has_rooftop == true` (`apex_tower`).
5. **Minigame & Choice Task Coverage**
   - Verify `WorkMinigame`, all 5 `MinigameHub` puzzles (`sliding`, `reaction`, `pattern`, `memory`, `circuit`), and all 4 `AmongUsTasks` (`fix_wiring`, `card_swipe`, `calibrate_distributor`, `unlock_manifolds`) open interactively, accept player input cleanly, record scores/PBs, and release `GameState.ui_blocking` on completion.
   - Verify `DialogueBox` triggers an Among Us micro-task on active choices without double-stacking on choices that launch `WorkMinigame`/`MinigameHub`.
6. **Simulated Stock Exchange & Economy Conservation**
   - Confirm `MarketSim` prevents negative wallet balances, tracks exact cost basis & unrealized P&L, deterministic seeded ticks advance prices reproducibly, and Research unlocks insights (`-10 Energy`).
7. **Modular Streaming & Performance**
   - Confirm `InteriorContainer.get_child_count() <= 1` at all times, `LevelContainer.visible == false` while indoors, clean unload on street return, and healthy frame times.

## Reporting Standard
Always report exact counts (`passed / failed`, exit codes, assertions, performance metrics, and any engine warnings observed) and fix reproducible bugs before signing off.
