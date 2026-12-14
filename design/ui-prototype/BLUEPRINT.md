# UI prototip: Godot implementation blueprint

Concept only. The in-game HUD stays **Ko'k lavha** (production/style-bible.md section 8, scripts/hud.gd)
until Firdavs picks this look. Interactive prototype: `design/ui-prototype/index.html` (open in a browser;
top bar switches screens and states). Starter controller: `design/ui-prototype/godot/hud_controller.gd`.

## 1. What was changed from the pasted spec (project rules win)

| Spec | Prototype / game |
|---|---|
| Chevrolet Damas, Cobalt/Gentra, Malibu, Tracker | Damoq, Matis, Uchqun, Neksus, Kobra (scripts/car_factory.gd), no badges |
| Payme / Click | **Hamyon** wallet app |
| Yandex taxi | **Yo'lchi** |
| Avtoelon | **Avtobazar** app |
| UZTELECOM 5G | **LOLA 5G** (invented operator) |
| GAI / IIBB | **YPX** (as in scripts/crime.gd) |
| Radio "O'zbegim taronasi" | our stations: Toshkent FM, Maqom FM, Retro 90, Lo-fi Chilonzor (scripts/radio.gd) |
| Online beta | menu item disabled, "TEZ ORADA" (single-player only) |
| To'pponcha, Avtomat slots | shown, greyed, marked **KONSEPT** (game has fist fights only) |
| "Busted / Wasted" style screens | own wording: "YPX USHLADI", "SHIFOXONADA UYG'ONDINGIZ", with a real consequence line |
| backdrop-filter blur | fine in HTML; **not** in Godot (see 5) |
| Montserrat/Inter + JetBrains Mono | our fonts Unbounded + Manrope, tabular figures (`tnum`) for numbers |
| Commas in money | spaces, as `UI.fmt` (14 500 000) |

Every shop/bank screen opens only after the real step in the real place (talk to the salesman, walk to the ATM),
never from a marker circle.

## 2. Godot version

Godot 4.8 stable shipped on 10 Dec 2026 (texture streaming, built-in 3D trails, .NET 10 for C#).
The project is on 4.7.2. Everything below and `hud_controller.gd` run on 4.7.2 (checked headless) and need
nothing from 4.8. Upgrade separately; texture streaming may help VRAM on the RTX 3050, but that is a map/perf task.

## 3. Node hierarchy

```
Main
├─ World (3D)
├─ HudLayer        CanvasLayer layer=10   hud_controller.gd   (gameplay HUD)
│  └─ Root          Control full-rect, offsets = safe area, modulate.a = calm/busy
│     ├─ Radio        top-left, auto-fades 3 s after a station change
│     ├─ Sys          top-left under radio: save toast, error card
│     ├─ Compass      top-centre, custom _draw, redraw only when heading moves > 0.25°
│     ├─ Alerts       top-centre column: fuel, engine, speed camera (amber/red)
│     ├─ TopRight     cash, bank, district | clock | weather, wanted stars, equipped item
│     ├─ Minimap      bottom-left (existing scripts/minimap.gd: static layer drawn once)
│     ├─ Vitals       3 slim ProgressBars (4 px) + % labels
│     ├─ Mission      RichTextLabel bottom-centre, hides while a dialog is open
│     ├─ VehicleKeys  bottom-right, driving only
│     ├─ Gauge        bottom-right, driving only, custom _draw
│     ├─ Toasts       VBox above the gauge (no overlap by construction)
│     ├─ Prompt       world-anchored badge (unproject the NPC/door position each frame)
│     └─ Touch        joystick + buttons, visible only in mobile mode
├─ OverlayLayer    CanvasLayer layer=20   dialog, mission banners, item wheel, letterbox
├─ MenuLayer       CanvasLayer layer=30   pause+map, showroom, bank, phone, settings
└─ SystemLayer     CanvasLayer layer=40   loading screen, network banner, fatal error card
```

One CanvasLayer per group keeps draw order fixed and lets a whole group hide with `visible = false`
(hidden CanvasItems cost nothing). Build trees in code, like the rest of the game's UI.

## 4. Theme and tokens

Put the prototype's CSS variables in one `Theme` resource or a const block (as `hud_controller.gd` does):
glass `#0C1018B3`, card `#121824DB`, text white, sub 68% white, cyan `#00F0FF`, gold `#FFB800`,
health `#10B981`, armour `#0EA5E9`, stamina `#F59E0B`, police blue `#2563EB`, red `#EF4444`.
Text shadow: `font_shadow_color` black 82%, `shadow_offset_y` 3. Numbers: Manrope with
`FontVariation.opentype_features = {"tnum": 1}` so money and speed never jitter.

## 5. Glass without freezing the GPU

Screen-read blur (`hint_screen_texture` + mip blur, BackBufferCopy) froze his laptop and was removed. Use, in order of cost:

1. **Plain translucent StyleBoxFlat** (default for HUD): bg alpha 0.70-0.86, 1 px border white 10%, shadow 12.
2. **Menus only:** when a full-screen menu opens, grab the frame **once** (`get_viewport().get_texture().get_image()`),
   shrink it 8x on a worker thread, blur it there, show it as a TextureRect behind the menu. Never per frame.
   `scripts/glass.gd` `Glass.Backdrop` already does this.
3. Never put a blur shader on HUD widgets that are visible while playing.

## 6. Motion

- Entrances: `create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)`, 0.16-0.26 s
  (close to `cubic-bezier(0.16,1,0.3,1)`); exits 0.12-0.14 s. No bounce.
- One tween per widget, `kill()` the old one first.
- Dynamic opacity: Root alpha 0.72 when walking calmly, 1.0 when driving, wanted > 0, alert, damage or
  money change (`bump()` holds it for 2 s).
- Wanted stars: alternate police blue and red; period `1.3 - 0.16 * stars` s. Colour override only, no redraw.
- Loading screen: `AnimationPlayer` with one 26 s animation on the artwork's `scale` and `position`
  (Ken Burns, ping-pong); tips swap every 5 s with a 0.4 s fade.
- Banners and cutscenes: `AnimationPlayer` tracks for letterbox bars (0 -> 96 px), title, gold bar width.
  Mission fail: grayscale the 3D view with the existing post-process, not a canvas shader.
- Phone: slide up 120 px + fade, 0.42 s.

## 7. Mobile (later, keep the code ready)

- Safe area: `DisplayServer.get_display_safe_area()` vs `window_get_size()`, converted to canvas units,
  applied as offsets on Root (`_apply_safe_area()` in the starter). Re-run on `size_changed`.
- Touch: left stick (Godot 4.7+ `VirtualJoystick` node, or the starter's buttons), right: sprint, jump,
  interact, car; in a car: steer left/right, gas, brake pads. Opacity from settings (default 60%).
- Layout differences (see prototype "Mobil" mode): minimap and vitals move to top-left, mission text to top-centre,
  speedometer scales to 78% left of the pedals.
- Stretch: `canvas_items`, aspect `expand`, base 1920x1080; test 19.5:9 (2340x1080) with a notch.
- Phones: Mobile renderer, 30 FPS cap option, no shadows on HUD StyleBoxes over 8 px, keep HUD redraws to
  needles and labels.

## 8. Performance budget

HUD script <= 1.5 ms per frame on the target (same as Ko'k lavha). Redraw only changed widgets
(`queue_redraw()` on value change). No per-frame `add_child`/`queue_free` except toasts. Labels: set
`text` only when the value string changes.

## 9. Input map

`ui_cancel` Esc (back/pause), `item_wheel` Tab hold (Time.scale 0.3 while open, slot by mouse angle or
right stick), `interact` E, `car` F, `phone` P, `map` M, dialog choices 1-3, `retry` R.

## 10. Trying the starter

It is not loaded by the game (design/ has a .gdignore). To try it, copy `hud_controller.gd` into a scratch
project and `add_child(load("res://hud_controller.gd").new())`, then set `cash`, `wanted`, `in_car`,
`speed_kmh`, `heading_deg`, call `set_mission()` and `toast()`. Checked on Godot 4.7.2 headless: runs 90 frames
with no errors, money formats "14 500 000".
