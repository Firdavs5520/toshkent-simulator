---
name: ts-water
description: Make water in a Godot 4.7 city look right - canals and ariqs, the Ankhor and Bozsuv canals, fountains, puddles, lakes, with depth colour, refraction, reflections, foam, flow, rain ripples and cheap fallbacks. Use when water looks like blue plastic or costs too much.
---

# Water (city canals, ariqs, fountains, puddles)

Tashkent water is mostly **small and moving**: ariq ditches along streets, canals (Ankhor,
Bozsuv, Salar), fountains (Amir Temur square area), park lakes, and rain puddles. No ocean needed.

## One shader, a few presets
`shader_type spatial; render_mode cull_disabled, depth_draw_always;` (transparent)
- Depth colour: read `hint_depth_texture` to get water thickness; mix shallow (green-brown, ariq
  water is murky) to deep colour by thickness; alpha from thickness so edges fade (no hard line).
- Refraction: offset `hint_screen_texture` UV by normal.xy * 0.02 * thickness.
- Normals: two scrolling normal maps along the **flow direction** (UV2 or a flow map), speeds 0.03 and
  0.05, different scales. Flow direction for canals = along the OSM `waterway` line direction.
- Reflection: rely on SSR (`Environment.ssr_enabled`) and the sky; one `ReflectionProbe` per big
  lake. Fresnel term `pow(1.0 - dot(NORMAL, VIEW), 5.0)`.
- Foam: at thickness < 0.15 m and around obstacles; animated noise mask.
- Rain: add ripple normal map (flipbook) scaled by the global `wetness`/`rain` parameter.
Presets as `ShaderMaterial` resources: `ariq`, `canal`, `fountain`, `lake`, `puddle`.

## Geometry
- Canals and ariqs: generate ribbons from OSM `waterway=canal|ditch|drain` lines with width from
  `width` tag (ariq 0.6-1.2 m, canal 8-30 m), water surface 0.3-0.8 m below the banks; concrete
  banks mesh.
- Puddles: decals or a mask in the road shader (cheaper than meshes); visible only when wet.
- Fountains: GPU particles with `collision` + a looping water surface; sound emitter.

## Gameplay
Driving into a canal: car floats 1 s, sinks, player swims out, car goes to impound (fee). Water area
`Area3D` slows walking and plays splash audio.

## Low settings
No refraction, no SSR, single normal map, opaque with fresnel tint. Keep it under one draw call per
water body; merge ariq ribbons per chunk.

## Sources
- Godot docs: Spatial shaders, screen-reading shaders (hint_screen_texture, hint_depth_texture), SSR
- Valve, "Water Flow in Portal 2" (Alex Vlachos, SIGGRAPH 2010, flow maps)
- OpenStreetMap wiki: Key:waterway
