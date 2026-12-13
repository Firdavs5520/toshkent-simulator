---
name: ts-facial-lipsync
description: Add talking faces to characters in Godot 4.7 cutscenes and phone calls - visemes from audio or text, blend shapes or jaw bone, Uzbek and Russian phoneme mapping, blinks, eye and head look-at, simple emotions, and a cheap fallback for Mixamo bodies without face rigs. Use when characters talk with frozen faces or mouths flap randomly.
---

# Facial animation and lip sync

Reality check for this project: the Mixamo characters have **no facial blend shapes**, only a head
bone (some have jaw). So there are two levels.

## Level 1: no face rig (works today)
- Jaw/head: drive the head bone with small nods on stressed syllables, and (if a jaw bone exists)
  open it from the audio **amplitude**: read the bus peak with
  `AudioServer.get_bus_peak_volume_left_db(bus_idx, 0)` on a dedicated "Dialogue" bus, map -40..-6 dB
  to 0..1, smooth 20 Hz, rotate jaw 0..12 deg.
- Look-at: `LookAtModifier3D` (verified in 4.7: `target_node`, `bone_name`, `use_angle_limitation`,
  `primary_limit_angle`, `duration`) on the head bone, target = the other speaker's head; limit to
  ~70 deg, `duration` 0.3 for smooth turns.
- Body: talk gestures (Mixamo "Talking" clips) on the upper body via AnimationTree blend; vary every
  4-6 s.
- Camera: frame shoulders-up less often; use over-the-shoulder and two-shots so faces matter less.

## Level 2: face blend shapes (new characters)
- Make or buy heads with the 15 Oculus/ARKit-style visemes (sil, PP, FF, TH, DD, kk, CH, SS, nn, RR,
  aa, E, ih, oh, ou) + blink L/R + brow up/down + smile + frown. Blender shape keys export in GLB as
  blend shapes (see `blender-facial-shapekeys`).
- Visemes from text: Uzbek Latin is close to phonetic, map letters directly:
  `b p m -> PP`, `f v -> FF`, `t d n l -> DD`, `k g q g' x h -> kk`, `ch j sh -> CH`, `s z ts -> SS`,
  `r -> RR`, `a -> aa`, `e -> E`, `i -> ih`, `o o' -> oh`, `u -> ou`. Russian: transliterate first.
- Timing: if you have the audio, force-align with an offline tool (e.g. Rhubarb Lip Sync, MIT, gives
  a timed mouth-shape list from WAV + text; run it in the tools pipeline, not in game) and store the
  track as an `Animation` per line.
- Blend: 60-80 ms ease between visemes, never full weight (0.7 max), coarticulation by blending the
  next viseme in early.

## Always
- Blinks every 2-6 s (random), 120 ms, plus on head turns.
- Micro head motion (noise, 1-2 deg).
- Emotion layer from the dialogue line tag `[happy] [angry] [sad]` sets brows and mouth corners.

## Sources
- Godot docs: LookAtModifier3D, blend shapes in MeshInstance3D, AnimationTree, AudioServer bus peaks
- Rhubarb Lip Sync (github.com/DanielSWolf/rhubarb-lip-sync, MIT)
- Oculus/Meta viseme reference (15 visemes)
- Class properties verified in Godot 4.7 headless
