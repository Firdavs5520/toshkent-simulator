---
name: ts-vehicle-physics
description: Make cars in a Godot 4.7 open-world game drive well - arcade or VehicleBody3D, steering, throttle and brake curves, grip, handbrake drift, weight transfer, ABS, collisions and damage. Use when driving feels floaty, twitchy, slow to stop, slides like ice or feels like a box.
---

# Vehicle physics for an open-world city game (Godot 4.7, Jolt)

Written for Toshkent Simulator. The player car today is `scripts/player_car.gd`: a
`CharacterBody3D` with arcade maths (`v`, `steer`, `heading`, `grip`, `nitro`). Traffic cars are
kinematic. Keep that split: the player car is the only one that needs real handling.

## 1. Pick the model first

| Model | When | Cost |
|---|---|---|
| Arcade `CharacterBody3D` (current) | City driving, phones, lots of cars, predictable | Cheap, full control, no tyre physics |
| `VehicleBody3D` + 4 `VehicleWheel3D` | Want suspension, body roll, real jumps and crashes | Needs tuning, more CPU, can flip |
| Custom `RigidBody3D` + raycast wheels | Want both control and physics (most shipped games) | Most code, best feel |

For this game: keep arcade for traffic, and move the player car to a **raycast RigidBody3D** or
`VehicleBody3D` only if crashes and body roll matter more than predictability. Never mix: one car
type, one model.

## 2. Arcade model done right (what to fix in player_car.gd)

Velocity is split into **forward** and **sideways** parts in the car's local frame every physics tick.

```gdscript
var vel := Vector3.ZERO            # world velocity
func _physics_process(dt: float) -> void:
    var fwd := -global_basis.z
    var right := global_basis.x
    var f_speed := vel.dot(fwd)
    var s_speed := vel.dot(right)
    # throttle / brake with curves, not constants
    var accel := throttle_curve.sample(absf(f_speed) / max_speed) * engine_accel * throttle
    if brake > 0.0 and f_speed > 0.5: accel = -brake_decel * brake
    f_speed += accel * dt
    f_speed -= signf(f_speed) * (rolling_drag + air_drag * f_speed * f_speed) * dt
    # lateral grip: kill sideways speed, less when handbrake / low grip
    var lat_grip := grip * (handbrake_grip if handbrake else 1.0)
    s_speed = move_toward(s_speed, 0.0, lat_grip * side_grip * dt)
    # steering: yaw rate grows with speed, then falls (no instant spin at 120 km/h)
    var steer_max := steer_curve.sample(absf(f_speed) / max_speed)
    var yaw_rate := steer * steer_max * clampf(f_speed / 4.0, -1.0, 1.0)
    rotate_y(yaw_rate * dt)
    vel = fwd * f_speed + right * s_speed + Vector3.UP * vel.y
    velocity = vel
    move_and_slide()
```

Rules:
- **Curves, not constants.** `throttle_curve`, `steer_curve` and `brake` as `Curve` resources in a
  `.tres` per car (data driven, tuned without code). Steering max falls from ~35 deg at 0 km/h to
  ~8 deg at top speed.
- **Steering input is smoothed** (`steer = move_toward(steer, target, steer_speed * dt)`), faster
  back to centre than out. Keyboard: 3-4 per s out, 6 back. Gamepad: use the stick directly with
  a small smoothing.
- **Braking is stronger than accelerating** (real car: ~8 m/s2 brake vs ~3 m/s2 accel for a
  small sedan). If the player says "it won't stop", brake decel is too low.
- **Reverse**: holding brake at < 1 km/h switches to reverse after 0.25 s; show "R" on the HUD.
- **Handbrake drift**: handbrake drops rear lateral grip to ~25 %, so `s_speed` survives, and adds
  a little extra yaw. Release restores grip over 0.4 s, which makes a drift exit instead of a snap.
- **Grip by surface**: raycast down, read the collider's `physics_material_override` or a group
  (`asphalt`, `dirt`, `ice`, `wet`) and multiply `grip`. Rain should cut grip to about 0.8, not 0.5.
- **Weight feel without physics**: tilt only the visual body: pitch from longitudinal accel, roll
  from lateral accel, both through a spring (`lerp` with 6-8 per s). Never tilt the collider.
- **Speed sense**: FOV +6..10 deg at top speed, camera shake from road noise, motion blur off by
  default (players get sick).

## 3. VehicleBody3D, if you switch

Verified in Godot 4.7: `VehicleBody3D` has `engine_force`, `brake`, `steering`;
`VehicleWheel3D` has `use_as_traction`, `use_as_steering`, `wheel_radius`, `wheel_rest_length`,
`wheel_friction_slip`, `suspension_travel`, `suspension_stiffness`, `suspension_max_force`,
`damping_compression`, `damping_relaxation`, `wheel_roll_influence`, and methods
`get_skidinfo()`, `get_rpm()`, `is_in_contact()`, `get_contact_normal()`.

Starting values for a 1.2 t city car:
- `mass` 1200, centre of mass **low** (move the collision shape up, or set `center_of_mass_mode`
  custom and put it ~0.3 m below the body centre). High CoM = flips.
- `suspension_stiffness` 40-60, `damping_compression` 0.3 x stiffness/10, `damping_relaxation`
  slightly more than compression, `suspension_travel` 0.2, `wheel_rest_length` 0.15.
- `wheel_friction_slip` front 2.5-3.0, rear 2.2-2.8 (rear lower = oversteer, drift-friendly).
- `wheel_roll_influence` 0.1-0.3: lower keeps it on four wheels.
- Steering: `steering = lerp(steering, input * max_angle(speed), 6 * dt)`.
- Skid marks and tyre squeal: use `get_skidinfo()` (1 = full grip, 0 = sliding).
- Jolt is the default 3D engine in this project; test at the 60 Hz physics tick it uses, and keep
  physics interpolation on so the camera does not jitter.

## 4. Collisions and damage

- Read impact on contact: the change in velocity over one tick (`last_impact` already exists).
  Below 4 m/s nothing, 4-12 dent + sound, above 12 big crash: camera kick, glass, engine smoke.
- Damage zones (front, rear, left, right) from the contact normal in local space. Each zone: dent
  the visual (swap a mesh or move vertices with a blend shape), lower `power` or pull steering.
- Never let damage make the car undrivable mid-mission without telling the player. Give a repair
  path (mechanic, phone call).
- Pedestrian hit: switch the NPC to ragdoll (see `ts-ragdoll`) and raise wanted level only if seen.

## 5. Tuning loop (do not tune by feel only)

1. Log speed (km/h), throttle, brake, steer, slip each tick into a ring buffer; draw it in the F3
   debug overlay.
2. Measure: 0-100 km/h time (small sedan ~11-13 s, arcade can be 7-8 s), 100-0 stopping distance
   (~40 m real, 25-30 m arcade), turning circle at 30 km/h (~11 m).
3. Change one number at a time and keep a table in the car's `.tres` comments.
4. Test on real map spots: Chilonzor wide avenue, a tight mahalla street, a roundabout, a bump.

## Checklist
- [ ] Car stops in under 30 m from 100 km/h
- [ ] No spin-out from a small steer at high speed
- [ ] Handbrake makes a controllable drift, release recovers
- [ ] Keyboard and gamepad both feel right (separate smoothing)
- [ ] Camera does not jitter at 60, 144 and 30 FPS
- [ ] Crashes give feedback in less than 100 ms (sound + shake)

## Sources
- Godot docs: VehicleBody3D, VehicleWheel3D, CharacterBody3D, physics interpolation (docs.godotengine.org, 4.x)
- Marco Monster, "Car Physics for Games" (2003): slip angle, weight transfer basics
- Common raycast-suspension car approach used in many arcade racers (spring force = stiffness x compression - damping x velocity)
- Measured Godot 4.7 class properties with `ClassDB` (headless) for this skill
