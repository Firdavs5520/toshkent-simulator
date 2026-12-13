---
name: ts-ragdoll
description: Add ragdolls and physical hit reactions to Mixamo-style humanoids in Godot 4.7 - PhysicalBoneSimulator3D setup, joint limits, partial ragdoll, blend back to animation with get-up, car hits, falls and performance limits. Use when NPCs need to fall when hit by a car or in a fight, or when ragdolls explode, jitter or tank the frame rate.
---

# Ragdolls (Godot 4.7)

Verified in 4.7: `PhysicalBoneSimulator3D` (a `SkeletonModifier3D`, has `active` and `influence`)
with methods `physical_bones_start_simulation(bones := [])`, `physical_bones_stop_simulation()`,
`physical_bones_add_collision_exception(rid)`.

## Setup once per character template (not per NPC at runtime)
1. Select the `Skeleton3D` of the imported Mixamo GLB, menu Skeleton > Create Physical Skeleton.
2. Delete bones you do not need: keep ~11-13 (Hips, Spine, Spine2, Head, both UpperArm, ForeArm,
   UpLeg, Leg). Fingers and toes cost a lot and add nothing.
3. Shapes: capsules for limbs, box for chest, sphere for head. Radius a bit smaller than the mesh so
   limbs do not overlap and fight.
4. Joints: Hips-Spine and Spine-Head `ConeJoint` (swing 30-45 deg, twist 20 deg); shoulders `ConeJoint`
   (swing 80, twist 40); elbows and knees `HingeJoint` with angular limit 0..140 deg. Default pin
   joints make "spaghetti" ragdolls.
5. Mass: total ~70 kg split roughly hips 15, chest 15, head 5, thigh 8, shin 4, upper arm 3, forearm 2.
6. Collision layer "ragdoll", mask world + vehicles, not other NPC capsules. Add a collision
   exception for the NPC's own `CharacterBody3D`.
7. Save this as the template scene; every NPC instance reuses it (instance at load, pool).

## Trigger
```gdscript
func go_ragdoll(impulse: Vector3, hit_point: Vector3) -> void:
    anim_tree.active = false
    body_capsule.disabled = true
    sim.physical_bones_start_simulation()
    var b := _closest_physical_bone(hit_point)
    b.apply_impulse(impulse, hit_point - b.global_position)
```
Car hit impulse: car velocity x car mass x 0.02-0.04, plus an upward part (0.3 x horizontal). Too much
and they fly like rockets; clamp to ~900 N*s.

## Partial ragdoll
`physical_bones_start_simulation(["mixamorig_LeftArm", ...])` with `influence` 0.3-0.6 for a limp arm
or a stagger; animation keeps the rest of the body.

## Get up
1. Wait until the hips' linear velocity < 0.3 m/s for 0.5 s (or 4 s max).
2. Read hips up-vector: face up or face down picks the get-up clip.
3. Move the character root to the hips position (on the floor), rotate yaw to the hips direction.
4. Stop simulation, play get-up from a pose that matches: blend `influence` from 1 to 0 over 0.3 s
   while the get-up clip plays.

## Rules
- Max 6 active ragdolls on PC, 2 on phones. Oldest one freezes (`stop_simulation` and keep the last
  pose as a static mesh, or despawn when not visible).
- Freeze after 8 s still. Never ragdoll beyond 40 m from the camera: play a fall animation instead.
- Physics interpolation is on in this project: call `reset_physics_interpolation()` when snapping the
  root after get-up.
- Keep it non-gory: no dismemberment, no blood pools (age rating).

## Checklist
- [ ] Ragdoll never stretches, explodes or sinks into the ground
- [ ] Car hits look heavy but not cartoon-like
- [ ] Get-up has no pop
- [ ] 6 ragdolls at once keep frame time under budget

## Sources
- Godot docs: PhysicalBoneSimulator3D, PhysicalBone3D, "Ragdoll system" tutorial
- Godot 4.7 class data checked headless with ClassDB
- Natural Motion / Euphoria public talks on active ragdoll (concepts only)
