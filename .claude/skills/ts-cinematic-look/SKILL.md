---
name: ts-cinematic-look
description: Give a Godot 4.7 game a cinematic, non-cheap look - tonemapper (AgX/Filmic/ACES), exposure, colour grading with a 3D LUT, contrast and saturation, glow, SSAO/SSIL, depth of field for cutscenes, vignette and film grain in a Compositor or screen shader, and a per-district or per-time look. Use when the game looks flat, washed-out, oversaturated or like a default engine scene.
---

# Cinematic look and colour grading

Verified in 4.7: `Environment.tonemap_mode` = Linear, Reinhard, Filmic, ACES, AgX (with
`tonemap_agx_white`, `tonemap_agx_contrast`); `adjustment_enabled`, `adjustment_brightness`,
`adjustment_contrast`, `adjustment_saturation`, `adjustment_color_correction` (Texture2D gradient or
**Texture3D LUT**); `Compositor` + `CompositorEffect` for custom post passes;
`CameraAttributesPhysical` (aperture, shutter, focal length) or `CameraAttributesPractical` for DOF.

## Order of work (do not grade a badly lit scene)
1. Lighting first: sun, sky ambient, GI (SDFGI or baked), SSAO on. Check in grey (override all
   albedo to 0.5) that shapes read.
2. Tonemapper: **AgX** for a modern filmic look with good highlight roll-off (bright skies, neon at
   night). Set `tonemap_exposure` so mid-grey sits right; white around 12-16.
3. Exposure: fixed per time-of-day key, or auto exposure with a narrow range. No pumping.
4. Grade with a LUT, last.

## Making a LUT
1. Take a screenshot (F12 in the debug menu) with `adjustment_color_correction` empty.
2. Paste a neutral 33x33x33 LUT strip (identity) into the image, grade the whole image in any editor
   (Krita, GIMP, Photoshop, DaVinci Resolve), export the strip.
3. Import the strip in Godot as a `Texture3D` (Import tab: "Texture3D", slices horizontal 33).
4. Assign to `adjustment_color_correction`, `adjustment_enabled = true`.
Keep LUTs subtle: the base image must already look good.

## A Tashkent palette (suggestion, matches the project's style skill)
- Day: warm sunlight, slightly teal shadows, saturation 1.05, contrast 1.08. Dust haze in summer
  lifts blacks a little.
- Golden hour: orange key, purple-blue shadows, stronger glow on windows.
- Night: sodium-orange street lights vs cool blue ambient, neon (the logo's green/cyan) can pop.
- Rain: desaturate 0.85, contrast down, reflections up.
Blend LUTs by time of day by swapping at keys with a short crossfade (two Environments, or a
Compositor pass that lerps two LUTs).

## Extras
- Glow: threshold ~1.0 HDR, intensity 0.6-0.8, bloom 0.05; more at night.
- SSAO radius 1-2 m for buildings; SSIL on high only.
- Vignette, grain, chromatic aberration: one small fullscreen shader in a `CompositorEffect` or a
  `ColorRect` with a `canvas_item` screen shader on top. Grain 2-3 % only, vignette 0.2. Off on low.
- DOF only in cutscenes and photo mode (`CameraAttributesPractical.dof_blur_far_enabled`).
- Sharpening: FSR/TAA settings on the Viewport; keep TAA or FXAA on (thin wires and fences shimmer).

## Checklist
- [ ] Sky never clips to flat white at noon
- [ ] Night is dark but readable (HUD contrast check)
- [ ] Skin tones look natural under each LUT
- [ ] Screenshots from 3 times of day look like the same game

## Sources
- Godot docs: Environment and post-processing, Compositor, Color correction with LUTs, Physical light and camera units
- Troy Sobotka, AgX notes; ACES documentation (Academy)
- Class properties verified in Godot 4.7 headless
