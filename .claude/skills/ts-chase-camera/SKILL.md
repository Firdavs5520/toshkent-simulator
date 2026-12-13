---
name: ts-chase-camera
description: Build the driving and on-foot cameras for a Godot 4.7 open-world game - chase cam with look-ahead, speed FOV, collision with SpringArm3D, recentre after mouse look, interior view, smooth hand-over between car and foot, cinematic and cutscene cameras. Use when the camera jitters, clips into walls, lags or makes players sick.
---

# Game camera (car + on foot)

## Rig
```
CameraRig (Node3D, top_level = true, follows target in _physics_process with interpolation on)
 └ Yaw (Node3D)          # player mouse/stick yaw
   └ Pitch (Node3D)      # pitch, clamped -60..+30 deg
     └ SpringArm3D       # spring_length = distance, margin 0.2, collision_mask = world only
       └ Camera3D
```
Verified Godot 4.7 props: `SpringArm3D.spring_length`, `margin`, `collision_mask`, `shape`,
`add_excluded_object()`. Exclude the player car and the player body RIDs or the arm collapses
into the car.

## Car chase camera
- Target point: car origin + up 1.6 m + forward `look_ahead = clamp(speed * 0.08, 0, 4)` m.
- Follow with **critically damped spring**, not `lerp(a, b, 0.1)` per frame (frame-rate dependent):
  `pos = pos.lerp(target, 1.0 - exp(-k * dt))` with k = 6-10 for position, 4-6 for yaw.
- Yaw follows the car's **velocity direction** when speed > 3 m/s (so drifts look right), the car's
  heading when slow.
- Mouse/stick look overrides; after 1.5 s without input it eases back behind the car over 0.6 s.
- Reverse: after 0.7 s of reversing, swing the camera to face backwards (optional setting).
- FOV: 70 base, + up to 10 at top speed, + 6 kick for nitro. `Camera3D.fov` tween 0.3 s.
- Shake: trauma model (`trauma` 0..1, shake = trauma^2, decays 1.5 per s), sources: crash, bump,
  gunshot nearby. Respect the "camera shake" setting (0 % / 50 % / 100 %).
- Distance by car class: city car 5.5 m, bus 9 m, moto 3.5 m.

## On-foot camera
- Over-the-shoulder offset x = 0.5 m, distance 3 m, height 1.6 m; aiming: distance 1.5 m, FOV 55.
- Collision: SpringArm3D with a `SphereShape3D` radius 0.25 so walls never clip.
- Fade the player mesh (`transparency`) when the camera is closer than 0.6 m.

## Hand-over (enter / exit car)
Blend between two rig states over 0.35 s with ease in-out: tween the rig's distance, height, FOV and
target node at the same time. Never cut instantly unless a door animation hides it.

## Interior view
Separate `Camera3D` at the driver head bone (BoneAttachment3D), near = 0.05, FOV 75, small head-bob
from road bumps, mouse look +-110 deg yaw. Toggle with V/C. Render the interior mesh only in this view
(`cull_mask` layer).

## Cutscene cameras
- Keep cameras as `Marker3D` paths in the mission scene; drive with an `AnimationPlayer` or Tween.
- Letterbox bars 0.25 s in, HUD hidden, input locked except "skip" (hold 1 s).
- Rule of thirds, 180-degree rule for dialogue, 35-50 mm equivalent (FOV 40-55) for faces.

## Comfort and settings
Invert Y, sensitivity (separate mouse and stick), FOV slider 60-100, shake slider, motion blur off by
default, "auto-centre camera" toggle.

## Checklist
- [ ] No jitter at 30/60/144 FPS (physics interpolation on, rig moved in physics step)
- [ ] Never inside walls or the car body
- [ ] Recentres after look, not while the player is still moving the mouse
- [ ] Car to foot hand-over has no pop

## Sources
- Godot docs: SpringArm3D, Camera3D, physics interpolation
- John Nesky, "50 Game Camera Mistakes" (GDC 2014)
- Squirrel Eiserloh, "Juicing your cameras with math" (GDC 2016, trauma-based shake)
- Mark Haigh-Hutchinson, "Real-Time Cameras" (2009)
