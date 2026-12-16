---
name: ts-road-decals
description: Add road and ground decals in the Godot 4.7 city - asphalt patches, cracks, oil stains, manhole rims, tyre marks, wet spots, dust - with Decal nodes or baked shader layers, inside the frame budget.
---

# Road and ground decals (Godot 4.7, Toshkent Simulator)

## Pick the technique first
| What | Use | Why |
|---|---|---|
| Lane lines, zebras, stop lines, arrows | road mesh UV + shader (osm_city road_mat) | thousands of them; must follow lanes; no per-object cost |
| Asphalt patches, cracks, oil stains, manhole rims, drain grates | `Decal` nodes near the camera, or a shader layer keyed by world-space noise | a few hundred visible at most |
| Tyre marks at junctions, dust near yards, wet spots after rain | shader layer (world noise x mask) | covers km of road for free |
| Graffiti, posters, stains on walls | `Decal` with `cull_mask` = buildings only | projects onto any wall shape |

Rule: if there would be more than ~300 visible at once, put it in the shader, not in Decal nodes.

## Decal node facts (checked headless in 4.7)
Properties: `size` (Vector3, Y = projection depth), `texture_albedo`, `texture_normal`, `texture_orm`,
`texture_emission`, `emission_energy`, `modulate`, `albedo_mix`, `normal_fade`, `upper_fade`, `lower_fade`,
`distance_fade_enabled`, `distance_fade_begin`, `distance_fade_length`, `cull_mask`, `sorting_offset`.
Project setting `rendering/textures/decals/filter` (default 3 = linear mipmaps anisotropic).

- **Compatibility renderer draws no decals in 4.7** (silently). Cloud shots with
  `--rendering-method gl_compatibility` will not show them: check decals with a Vulkan (Forward+) shot.
  Forward+ is what the player's PC uses.
- Forward+ clusters decals; keep under ~64 overlapping one tile on screen.
- Always set `distance_fade_enabled = true`, begin 40-60 m, length 15 m. Far decals cost and alias.
- `cull_mask`: put cars, people and props on their own visual layers and leave those bits out, or a
  stain will paint the car parked on it.
- On terrain relief (Terrain.h), give `size.y` 1.5-3 m so the box still reaches the ground on a slope;
  `upper_fade`/`lower_fade` 0.3 hide the edges. Rotate to the road direction, not to the slope.
- `normal_fade` 0.5 stops a ground decal from smearing onto kerb sides.
- One shared texture atlas per decal family (cracks, stains, patches), several regions via UV is not
  possible on Decal: use 4-8 separate small textures (512 px) instead, loaded once and reused.

## Placement in this project
- Spawn decals per city tile in `_fill_tile` (layer 5 materials or later), seeded by tile id so they
  are the same every run; free them with the tile.
- Place by data: patches and cracks on old asphalt (road class 2), manholes along the road centre
  every 40-80 m with jitter, oil stains at stop lines and bus stops, tyre marks inside junction polygons.
- Never on crossings or lane arrows (check the stop-line and crossing lists first).

## Textures
- Make them ourselves: `tools/thirdparty/mm_export.sh OUT 512 file.ptex` renders Material Maker graphs
  (splatter, cracks, stains) to albedo/normal/orm PNGs. No downloaded textures unless CC0 and credited.
- Albedo alpha is the mask. Keep colours close to the asphalt (dark, low saturation): bright decals look fake.

## Check
1. Vulkan shot from the same place before/after (`PREVIEW=1`, default renderer).
2. Frame time with and without decals at a busy junction: under 0.3 ms GPU extra.
3. Walk camera at 1.7 m: no decal floating above or cut by kerbs; no decal on cars.
