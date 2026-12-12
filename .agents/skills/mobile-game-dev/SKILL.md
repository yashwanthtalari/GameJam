---
name: mobile-game-dev
description: >-
  Mobile & Android Godot 4.8 game development skill for ONE MORE DAY.
  Covers Android export presets, ETC2/ASTC texture compression, mobile/compatibility
  renderer tuning, responsive CanvasLayer UI & safe areas, virtual touch joystick +
  screen-drag camera look, APK signing/verification, and ADB deployment.
---

# Mobile Game Development Skill (`ONE MORE DAY` — Android / Godot 4.8)

Use this skill when adapting scenes, controls, UI, rendering, or build pipelines for Android smartphones and tablets.

## 1. Mobile Renderer & Texture Rules
- Ensure `project.godot` includes:
  - `textures/vram_compression/import_etc2_astc=true`
  - `rendering/renderer/rendering_method.mobile="gl_compatibility"` (maximum compatibility across Adreno/Mali GPUs) or `"mobile"` for Vulkan Mobile.
- Avoid desktop-only assumptions (`DISPLAY_SERVER_WINDOW_MODE` fullscreen toggles on headless/mobile check `OS.has_feature("mobile")`).

## 2. Touch Input & On-Screen Controls (`touch_controls.gd`)
- Desktop `WASD` + `Mouse Capture` cannot be used directly on mobile touchscreens.
- Enable `TouchControls` automatically when `OS.has_feature("mobile")` or `DisplayServer.is_touchscreen_available()` is true:
  - **Left Thumb Zone:** Virtual analog joystick feeding continuous `(x, y)` directional vector directly to `Player.mobile_move_vec`.
  - **Right-Half Screen Drag (`InputEventScreenDrag`):** Rotates player yaw & `CamPivot` pitch cleanly without locking/capturing the pointer.
  - **Thumb Action Buttons:** `E` (Interact / Dialogue Next), `Q` (Door / Elevator), `Shift` (Sprint toggle), `J` (Journal), and `Esc` (Pause) styled using crisp CC0 Kenney icons.
- Automatically hide `TouchControls` whenever any modal (`DialogueBox`, `MinigameHub`, `AmongUsTasks`, `WorkMinigame`, `StockExchangeUI`, `BuildingMenu`, `Journal`, `Pause`) is active so touchscreen players tap buttons directly.

## 3. Android Export Pipeline & Verification
1. Verify export templates exist in `%APPDATA%\Godot\export_templates\4.8.stable\` (`android_debug.apk`, `android_release.apk`, `version.txt`).
2. Verify `export_presets.cfg` defines `[preset.1]` (`platform="Android"`, `arm64-v8a` & `armeabi-v7a` enabled, ETC2/ASTC enabled).
3. Export debug/release APK cleanly via CLI:
   ```powershell
   $godot = "C:\Users\Yashwanth Talari\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
   & $godot --headless --path "c:\Users\Yashwanth Talari\Desktop\Game\game" --export-debug "Android" "build/ONE_MORE_DAY.apk"
   ```
4. Verify APK integrity (`apksigner verify` / `aapt` or unzip manifest check) and install/launch on device with `adb install -r build/ONE_MORE_DAY.apk`.
