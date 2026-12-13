---
name: ts-open-world-streaming
description: Stream a large real-map city in Godot 4.7 without hitches - chunk grid, threaded loading with ResourceLoader.load_threaded_request, spreading node creation over frames, MultiMesh and LOD/HLOD for buildings, visibility ranges, occlusion culling, shader warm-up, memory budget for 8 GB RAM PCs, and floating origin questions. Use when driving fast causes stutter, loading spikes, or RAM runs out.
---

# Open-world streaming

Project facts: real OSM Tashkent (~41k generated buildings), `scripts/chunked_mm.gd`, building
textures size-limited to 1024, owner's PC 8 GB RAM + RTX 3050, earlier "60 -> 0 -> 60 FPS"
stutter.

## Chunks
- Grid 128 m (city) cells keyed by `Vector2i`. Each chunk = data (building footprints, props,
  roads) + built nodes.
- Rings around the camera: **active** (r <= 2 chunks: full detail, collisions, NPC spawns),
  **visible** (r <= 5: meshes only, merged per chunk, no collision), **far** (r <= 10: HLOD
  impostor blocks or one merged low mesh per 4x4 chunks).
- Predict: load in the direction of travel (speed x 4 s ahead).

## Never build on the main thread in one frame
- Load resources with `ResourceLoader.load_threaded_request(path)` and poll
  `load_threaded_get_status`; take with `load_threaded_get` when loaded.
- Generate meshes (ArrayMesh/SurfaceTool) in `WorkerThreadPool.add_task`; only `add_child` on the
  main thread, and **spread it**: a queue that adds at most N nodes or 2 ms per frame
  (`Time.get_ticks_usec()` budget).
- Pool and reuse chunk node trees instead of `queue_free` + new.

## Draw cost
- One `MultiMeshInstance3D` per building model type per chunk; merge unique meshes per chunk.
- `visibility_range_begin/end` + `visibility_range_fade_mode` on chunk meshes for LOD swap;
  automatic mesh LOD at import for GLB models.
- Occlusion culling: bake `OccluderInstance3D` boxes from building footprints (cheap and big
  win in a dense city); enable in Project Settings.
- Shadows: `directional_shadow_max_distance` 150-250 m; far chunks `cast_shadow = off`.

## Hitches that are not loading
- First-time shader compiles: show every material once during the loading screen (spawn one
  instance of each in front of the camera for a frame), and keep the material count small
  (shared materials + per-instance params).
- Physics: static collisions only in active ring; `HeightMapShape3D`/boxes, not trimeshes.
- GC: avoid creating dictionaries/arrays per frame in traffic/crowd code.

## Memory (8 GB PC)
Target < 3 GB process. Measure with `Performance.get_monitor(Performance.MEMORY_STATIC)` and the
video memory monitor. Unload chunk resources beyond the far ring; keep texture streaming on if
available in your build, compress all textures (VRAM compressed, mipmaps).

## Floating origin
Map bbox is ~20 km; float precision at 10 km is ~1 mm - fine for this size. Only needed if the
map grows past ~30-40 km from the origin (Amir Temur square).

## Measure
F3 overlay: frame time graph, chunks per ring, nodes added this frame, loads in flight. Record a
drive along a fixed route and compare max frame time before/after each change.

## Sources
- Godot docs: Background loading (ResourceLoader threaded), WorkerThreadPool, Occlusion culling, Visibility ranges (HLOD), Mesh LOD, MultiMesh, Optimizing 3D performance
