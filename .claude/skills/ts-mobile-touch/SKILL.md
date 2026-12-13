---
name: ts-mobile-touch
description: Port the Godot 4.7 PC open-world game to Android and iOS - Mobile renderer limits, export templates and signing, touch controls with the built-in VirtualJoystick, driving and on-foot touch layouts, safe areas, thermal and memory budgets, asset size, and store builds. Use when planning or doing the phone version.
---

# Phone version (Android first, then iOS)

Store release is only after the PC game is polished (owner's rule). This skill is for preparing the
code now so the port is not a rewrite.

## Renderer and budget
- Use the **Mobile** renderer for phones (Forward+ for PC). Avoid features Mobile lacks or makes
  slow: SDFGI, SSIL, volumetric fog, many real-time shadows. Plan: baked/ambient light, 1 shadow
  cascade, fewer lights (max 8 per object on Mobile).
- Target: 30 FPS stable on a mid phone (Snapdragon 7-series / Helio G99), 60 optional on high end.
  Memory under ~1.5 GB, APK/AAB base under 150 MB with the rest as asset packs.
- Textures: ETC2/ASTC (Project Settings > Rendering > Textures > VRAM compression: enable
  ETC2/ASTC for mobile export). Max 1024 for buildings (already the project rule).

## Touch controls
Verified in 4.7: built-in `VirtualJoystick` control (`joystick_mode`, `joystick_size`, `tip_size`,
`deadzone_ratio`, `clampzone_ratio`, `action_left/right/up/down`, `visibility_mode`). It feeds
InputMap actions, so gameplay code keeps using `Input.get_vector`.
- On foot: left joystick (move, dynamic position), right half of screen drag = camera, buttons:
  jump/run, action (enter car, talk), phone.
- Driving: two options in settings: (a) left/right steering buttons + gas/brake pedals on the right,
  (b) tilt steering (`Input.get_accelerometer()`), plus handbrake, horn, camera, exit.
- Buttons >= 9 mm (about 64 px at 1080p), 30 % opacity when idle, layout editor in settings.
- Haptics: `Input.vibrate_handheld(20)` on crashes and button presses (setting).
- Respect safe areas: `DisplayServer.get_display_safe_area()`; keep HUD out of notches.

## Lifecycle
- Pause and autosave on `NOTIFICATION_APPLICATION_PAUSED` / focus out; resume to the pause menu.
- Lower frame rate cap in menus (`Engine.max_fps = 30`), low-processor mode in the phone UI.
- Thermal: detect frame time creeping up over minutes and drop resolution scale
  (`get_viewport().scaling_3d_scale` 0.7-0.85).

## Export
- Android: install Android build template, keystore (debug for tests; upload key in Play App
  Signing for release), target the current Play target API level, AAB for Play.
- iOS: needs a Mac with Xcode and an Apple developer account; export Xcode project, sign there.
- Same code base; platform checks with `OS.has_feature("mobile")`.

## Sources
- Godot docs: Exporting for Android / iOS, Mobile renderer, VirtualJoystick (4.7), DisplayServer safe area
- Google Play target API policy; Apple App Store review guidelines
- Class properties verified in Godot 4.7 headless
