---
name: ts-cloth-hair
description: Add secondary motion to clothes, hair, scarves, chapan robes, headscarves and car mascots in Godot 4.7 - SpringBoneSimulator3D jiggle chains, SoftBody3D where it is worth it, baked cloth from Blender, wind, collisions, and budgets. Use when clothes and hair look stiff or glued on, or when cloth sims are too slow.
---

# Cloth and hair (cheap but alive)

Verified in 4.7: `SpringBoneSimulator3D` (spring bone chains, `external_force`, collisions, child
collisions), `SoftBody3D` (`simulation_precision`, `total_mass`, `linear_stiffness`,
`pressure_coefficient`, `damping_coefficient`, `drag_coefficient`).

## Choose
| Need | Use |
|---|---|
| Ponytail, long hair, headscarf tail, belt ends, chapan hem, bag strap, car air freshener | **SpringBoneSimulator3D** on extra bones |
| Flag, market awning, laundry on a line, curtain in a doorway | `SoftBody3D` (few vertices) or vertex-shader wind |
| Long dress during a cutscene close-up | Bake cloth in Blender (`blender-animation`), play as animation |
| Far NPCs | nothing, or vertex-shader sway |

## Spring bones
1. In Blender, add 3-6 bones down a hair lock or cloth flap, weight paint (see
   `blender-character-rigging`). Export GLB.
2. Add `SpringBoneSimulator3D` as a child of `Skeleton3D` after the AnimationTree output. One setting
   per chain: root bone, end bone, stiffness 0.5-2, drag 0.3-0.6, gravity small.
3. Collisions: sphere/capsule colliders on head, neck, chest, thighs so hair does not go through.
4. Wind: set `external_force` from the global weather `wind` vector x 0.2.
5. Reset when teleporting (`reset()`), otherwise chains whip around.

## Shader sway (far and cheap)
Vertex shader: offset vertices by `sin(TIME * f + world_pos.x) * amount * vertex_mask`, mask painted in
vertex colour (0 at roots). Good for awnings, trees, flags, long skirts at distance.

## Budget
Spring chains only on NPCs within 20 m (disable the modifier `active = false` beyond). SoftBody3D max
3-4 in view on PC, 0-1 on phones.

## Sources
- Godot docs: SpringBoneSimulator3D, SkeletonModifier3D, SoftBody3D
- Class properties verified in Godot 4.7 headless
