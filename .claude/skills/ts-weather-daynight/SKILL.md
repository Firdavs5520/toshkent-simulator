---
name: ts-weather-daynight
description: Build a day-night cycle and weather for a Godot 4.7 open-world city - sun and moon path for Tashkent latitude, sky, ambient and fog by hour, street lights and window lights at night, rain, wet roads, snow, dust, wind, and how gameplay reacts. Use when nights look flat or black, rain looks fake or weather costs too many FPS.
---

# Day-night and weather

Project context: `scripts/weather.gd` (`set_weather`, `night_factor(h)`, `sun_angle(h)`,
GPU particles for rain/snow). Settings auto-detect weak GPUs (keep a low profile for 8 GB RAM +
RTX 3050 laptops).

## Time
- Game hour runs at 1 real minute = 1 game hour by default (setting: 30 s .. 2 min). Store
  `hour` as float in the save.
- Sun for Tashkent (41.3 N, 69.3 E): elevation at noon about 72 deg in June, 25 deg in December.
  Simple model: `elev = (90 - 41.3 + 23.44 * sin(2*PI*(day_of_year - 81)/365)) * sin(PI*(h-6)/12)` for
  daylight hours, azimuth sweeping east (90) to west (270) through south (180). Sunrise ~5:00 June,
  ~7:50 December. Good enough for gameplay.
- Rotate the `DirectionalLight3D` from this. Moon: a second directional light at night, energy 0.08,
  cool colour, shadows off on low settings.

## Light keys (interpolate between these with a Gradient/Curve, not if-chains)
| Hour | Sun energy | Sun colour | Ambient | Fog density |
|---|---|---|---|---|
| 6 | 0.4 | warm orange | 0.35 sky | 0.012 haze |
| 9 | 1.0 | white-warm | 0.6 | 0.006 |
| 13 | 1.2 | white | 0.7 | 0.004 (summer dust 0.008) |
| 18 | 0.6 | orange | 0.45 | 0.008 |
| 20 | 0.0 | - | 0.2 blue night | 0.01 |
| 0 | 0.0 | moon 0.08 | 0.12 | 0.012 |
Use `light_temperature` (Kelvin, exists in 4.7 `Light3D`) if physical light units are on.

## Sky
`ProceduralSkyMaterial` is cheap; `PhysicalSkyMaterial` (rayleigh, mie, turbidity, `night_sky`
texture) looks better at sunset. Change `Sky.process_mode` to incremental/realtime only when time
actually changes (expensive radiance updates); update every 2-5 game minutes on low settings.

## Night city (this is where it looks good or bad)
- Street lamps: emissive mesh + a real `OmniLight3D`/`SpotLight3D` only for the ~16 nearest lamps;
  far lamps emissive only. Turn on at sun elevation < 4 deg, staggered (random 0-20 s).
- Windows: emissive mask on building materials with a per-building random seed; 30-60 % lit in the
  evening, 10 % after 1:00.
- Car headlights on at dusk; traffic tail lights emissive.
- Glow (bloom) on at night with a lower threshold; never let the screen go fully black: ambient
  floor 0.1 and auto exposure range limited.

## Weather states
clear, cloudy, rain, storm, snow (Dec-Feb), dust/haze (summer). Change by a Markov chain per game
hour, with a 2-4 game-minute crossfade of every parameter.
- Rain: GPU particles around the camera only (follow camera, box 30 m), plus a
  `GPUParticlesCollisionHeightField3D` (exists in 4.7, `follow_camera_enabled`) so drops stop at roofs.
  Splash particles on the ground near the camera. Screen drops only in car view (see `lens-raindrops`).
- Wet roads: one global shader parameter `wetness` 0..1 that lowers roughness and darkens albedo on
  road materials and adds puddle masks; dries over 20 game minutes after rain.
- Wind: global `wind` parameter for tree shaders, flags, rain angle.
- Snow: white accumulation by world-up normal in the shader, slower traffic, grip 0.7.

## Gameplay
Grip by weather (rain 0.85, snow 0.7), fewer pedestrians in rain (umbrellas), taxi demand up, some
missions only at night, radio mentions weather.

## Performance
Low profile: no volumetric fog, rain amount /3, no heightfield collision, sky updates every 5 min.
Measure with the profiler; weather should stay under 0.5 ms CPU.

## Sources
- Godot docs: DirectionalLight3D, Environment (fog, volumetric fog, glow), PhysicalSkyMaterial, GPUParticlesCollisionHeightField3D, physical light units
- NOAA solar position equations (simplified)
- Class properties verified in Godot 4.7 headless
