---
name: ts-photo-mode
description: Build a photo mode for a Godot 4.7 open-world game - pause, free camera with limits, FOV, roll, depth of field, exposure, filters and LUTs, frames and logo stamp, hide HUD and player, poses, time of day, high-resolution capture to the user folder and sharing. Use when adding a screenshot or photo feature players can show on Telegram or Instagram.
---

# Photo mode

## Flow
Pause menu > "Foto rejim" (or key P, or the phone camera app). Enter: `get_tree().paused = true`
except the photo-mode node (`process_mode = PROCESS_MODE_ALWAYS`), hide HUD, keep the world as is.

## Camera
- Free camera starts at the gameplay camera; move with WASD/sticks, Q/E up-down, slow modifier.
- Limit to a 12 m sphere around the player and keep it out of walls (SphereCast/SpringArm check),
  so it cannot be used to peek through the map.
- Controls: FOV 15-100, roll -30..30, focus distance + aperture (DOF via
  `CameraAttributesPractical`), exposure +-2 EV.

## Look
- Filters: list of LUT `Texture3D`s (see `ts-cinematic-look`): Natural, Golden, Retro 90s, Black and
  white, Neon night. Vignette and grain sliders.
- Time of day slider (photo only, restored on exit), weather off/on.
- Player: hide/show, pose list (Mixamo idle poses), expression if face rig exists, look at camera.
- Frames: thin border, Polaroid, "Toshkent Simulator" logo stamp (default on, removable).

## Capture
```gdscript
await RenderingServer.frame_post_draw
var img := get_viewport().get_texture().get_image()
var path := "user://photos/%s.png" % Time.get_datetime_string_from_system(false, true).replace(":", "-")
DirAccess.make_dir_recursive_absolute("user://photos")
img.save_png(path)
```
- Hi-res: temporarily set the viewport size or `scaling_3d_scale` > 1 (e.g. 2x) for one frame on
  strong GPUs; show "Saqlanmoqda..." for that frame.
- After saving: "Papkani ochish" (`OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))`)
  and copy-to-clipboard. Gallery tab inside the in-game phone reads `user://photos`.
- Never upload anything automatically (offline game, privacy).

## Sources
- Godot docs: Viewport.get_texture, Image.save_png, RenderingServer.frame_post_draw, CameraAttributesPractical, SceneTree.paused and process_mode
- Photo-mode feature sets common in modern open-world games (UI patterns only)
