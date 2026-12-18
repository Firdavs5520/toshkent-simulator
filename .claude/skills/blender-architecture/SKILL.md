---
name: blender-architecture
description: Model Toshkent Simulator buildings in headless Blender (bpy) with tools/bldkit - mahalla courtyard houses, panel blocks, landmarks, ornament, roofs - then QA, preview and export GLBs Godot 4.7 tiles onto OSM footprints. Use for any bldkit modelling or house-type library work.
license: MIT
metadata:
  author: toshkent-simulator
  version: "1.0.0"
---

# Buildings in Blender for Toshkent Simulator

Our buildings are written as Python, never clicked together and never downloaded. `tools/bldkit/*.py` build meshes
with `kit.Mod` and export one GLB per kit to `assets/bldkit/`. `scripts/bld_kit.gd` places the modules on OSM footprints.
This skill is the house rules. The generic Blender skills listed at the end hold the techniques.

## Setup (cloud container, once per session)

```bash
uv venv -p 3.11 /home/claude/bv && uv pip install -p /home/claude/bv/bin/python bpy   # Blender 5.0 as a module, ~1 min
# if bpy fails to load: apt-get install -y libegl1 libgl1 libgles2 libxkbcommon0 libsm6 libxi6 libxxf86vm1 libxfixes3 libxrender1
```

- With the pip module, `import bpy` comes before `import bmesh` / `mathutils`. A script gets its args after `--`.
- There is no `blender` binary: run `bv/bin/python script.py -- args`. The vendored skills' `run_in_blender.py`
  wants a binary. Import their `scripts/*.py` modules directly instead, as `tools/bldkit/qa.py` does.
- Start each build with `bpy.ops.wm.read_factory_settings(use_empty=True)`. Seed every `random.Random(name)` so the same input gives the same GLB.

## The kit contract (read `kit.py` header before changing anything)

| Rule | Value |
|---|---|
| Module frame (game/glTF) | X along the facade, Y up, +Z = street (out of the wall), wall plane z = 0. Blender = (x, -z, y). |
| House frame (`houses.py`) | x along the long side -L/2..L/2, +z street, -z courtyard (ayvon). Roof overhang stays inside L x W: the game scales the box to the footprint. |
| Materials | `atlas` (every opaque part: box-projected metre UVs inside a `kit.REGION` cell, `PAD` 3 cm) and `glass` (UV 0..1 per pane, COLOR = w/4, h/4, seed, kind). Add a surface by adding a region in `kit.REGION` + `atlas.py`, not a new material. |
| Vertex COLOR | rgb = tint multiplier, a = 1 where the instance wall paint applies, a ~0.5 = roof palette. Grime, rain streaks and splash bands are darker rgb on separate faces. |
| Variants | `<name>_lo` = simple version for 90-230 m (`kit.SIMPLE = True`), must have fewer tris. `<name>_sh` = shadow proxy box; only `_sh` casts shadows. |
| Ambient occlusion | baked into vertex colour (`bake_ao`, off with `--noao`). Keep it on for shipping GLBs. |
| Export | `export_scene.gltf(export_format='GLB', export_yup=True, export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_materials='PLACEHOLDER')`. Godot's shader sets the look, so a material in the GLB is only a slot. |
| Collision | Not in the GLB. The game builds `BoxShape3D` from the footprint (`osm_city.gd`, `osm_landmarks.gd`). Never add `-col` meshes. |

**Node names**: Godot's importer reads name suffixes. `-col/_col`, `-colonly`, `-convcolonly`, `-navmesh`, `-rigid`,
`-vehicle`, `-wheel/_wheel`, `-noimp`, `-occ` turn a mesh into another node type or drop it. The Kobra steering wheel
had to be renamed `steerwheel` for this reason. `qa.py` fails on these names.

## Realism rules (owner-approved, the Juma standard 12-17)

1. **Real depth everywhere.** Window reveals 0.2-0.3 m (`window(..., depth=0.26)`), door recesses, pilasters and
   cornices that stick out 5-15 cm, deep arches (ravoq) and pishtoq niches. A flat quad with a painted opening is a defect.
2. **Nothing identical.** Every house type has seeded variation: height, paint, wear, which windows have bars or ganch
   hoods, gas pipe run, satellite dish, AC boxes, laundry. Two neighbouring houses must never match.
3. **Match real photos.** Use internet photos of the real place as a view-only reference, never as a texture. Write the
   photo URL in the docstring of the type you model.
4. **Old-city mahalla vocabulary** (already in `houses.py` / `mahalla.py`): raised cement plinth, plastered walls with
   paxsa showing where plaster fell off, small barred street windows, blue frames, carved double doors, ayvon on carved
   wooden columns facing the courtyard, ishkom trellis, so'ri, steel gate with ornament, yellow gas pipe under the eaves,
   galvanised gutters, hip, gable or flat roofs with corrugated sheet.
5. **Ornament from geometry, not textures:** `kit.star8`, `kit.reg` (regular polygons), `kit.screen` (panjara lattice),
   `m_blank_girih`, `m_mosaic`, ganch hoods. Give ornament a few cm of relief so it catches light. Glazed tile goes in the
   `glazed` region with vertex-colour patterns. Make ornament fine near the camera and flat in `_lo`.
6. **Budget:** a house module under ~8k tris, a `_lo` under 1/3 of that, a landmark under 60k. Cut hidden faces: the
   back of a box sitting on a wall (`skip=("back",)`) and faces inside other boxes.

## Workflow for a new building type (sample first, roll out after the owner's 10/10)

1. Read the photos and the OSM footprint (size, storeys, roof). Pick the module frame and write the docstring: what it is, the reference URLs, the frame.
2. Model it as a function `build_<type>(rng)` returning `Mod`s, using the `kit` helpers. Make a `SIMPLE` branch for `_lo`.
3. Build: `bv/bin/python tools/bldkit/<file>.py -- <kit> assets/bldkit/<kit>.glb`.
4. QA: `bv/bin/python tools/bldkit/qa.py -- assets/bldkit/<kit>.glb [--only house_]`. The verdict is PASS (exit 0),
   FAIL (3) or NOT ASSESSED (4: a check was skipped or `--only` matched nothing; this is not a pass). Fix every **error**:
   z-fighting (two same-facing faces within 1 mm: move one 5 mm or delete it), degenerate faces, bad names, `_lo`
   heavier than its source, budget. Read the **warnings**: floating plates, inside-out strips, back-to-back faces.
   Some are fine on purpose, so check them in the preview.
5. Preview in Blender: `bv/bin/python tools/bldkit/lm_preview.py -- <glb> /tmp/prev.png` (3 views, Cycles).
   For wireframe or material sheets, import `.claude/skills/blender-asset-qa/scripts/review_shots.py`.
6. **Check in the game:** shots at max graphics (any `shot`/`tour` arg forces ultra) from the driver's view, pedestrian
   eye level, side and aerial. A Blender render is not proof. Post before and after shots.

QA baseline on main 5066c94 (errors, mostly z-fighting): b4 44, p5 36, p9 36, m9 34, mh (mahalla) 52, each landmark 0-3.
New work must not add errors. Fix old ones when you touch the module.

## Which vendored skill to load for what (all MIT, in `.claude/skills`, see THIRD_PARTY_SKILLS.md)

| Need | Skill |
|---|---|
| bpy 5.x API changes, headless patterns | `blender-core` (`references/api-changes-5x.md`, `bpy-patterns.md`) |
| Modular kits, snapping grid, trims | `modular-buildings`, `blender-game-kit`, `blender-environment-artist` |
| Procedural buildings, roofs, pipes and cables | `blender-procedural-modeling` |
| Geometry Nodes (scatter, arrays, ornament fields) | `blender-geometry-nodes`, `scenario-blender-geometry-nodes` |
| UV unwrap, texel density, atlas packing | `blender-retopology-uv` |
| Bake AO, normal and curvature maps for landmarks | `blender-texture-baking` |
| Wear, grime, rain streaks, decals | `blender-texturing` |
| PBR presets (plaster, brick, glazed tile, metal) | `blender-pbr-materials` |
| LOD chains, screen sizes, decimation | `blender-lod-pipeline`, `blender-game-optimization` |
| Deep mesh QA, re-import checks | `blender-asset-qa` (used by `qa.py`), `blender-interchange-qa` |
| glTF details, Godot import hints | `blender-export-pipelines` (`references/godot-web.md`), `scenario-blender-export` |
| Golden-hour or night look renders | `blender-time-of-day` |

GPL tools (BlenderGIS, blosm, sverchok, tree-gen) are fetch-only in `tools/thirdparty/manifest.tsv`. Use them to inspect
data, never as code that ships. `building_tools` (MIT, #143) can be read for its window and door algorithms.
