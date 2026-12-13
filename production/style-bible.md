# Toshkent Simulator: UI style bible (v0.9.15)

This is the reference for the whole HUD and UI. Every new screen is first drawn as a mockup on
the real OSM map and checked with the owner, then built pixel-close in the engine.
Approved reference: `preview/v0.9.14/hud-maket/3_M_xarita.png` (owner, 21:50, 2026-12-13).

## 1. Material: frosted glass
- The world behind menus is blurred: `Glass.Backdrop` takes a CPU snapshot of the frame and blurs it by halving.
  HUD is hidden for one frame first, so it never shows up in the blur.
- Panels are dark translucent glass: `Glass.Pane`, tint `GLASS` (0.047, 0.07, 0.1, 0.46), with a soft top highlight.
- Border style **F "Ipak ip"** (owner's choice, 22:30) is the default for every card and panel (`Pane.default_mode = 4`):
  - a 1 px hairline, white at the top, fading to the card's own colour at the bottom;
  - an inner highlight along the top;
  - a soft dark drop shadow, with no glow;
  - for the selected card, `set_selected(true)` (mode 5) makes the line brighter in its colour.
- Large surfaces (the maquette and the screen edges) fade into the world, with no hard edges.

## 2. Colour
- One accent colour: cyan `ICE` #9fe3ff (selection, route, progress, the current step).
- Green `MONEY` is used only for money; red `DANGER` only for danger, fines and low battery.
- Mission seals have their own type colour: gold for Hayot/Ish, ICE for Hujjat/Hikoya, red for Xavf.
- Text is `TXT` (white 92%); secondary text is `SUB` (white ~55%).

## 3. Type
- One font family, Manrope (variable weight), used in 3 sizes per screen.
- Headlines are light (300) and widely spaced: `Glass.spaced()` (P A U Z A).
- Small caps labels: `Glass.cap()`. Numbers use the plain font with no letter spacing.
- The font cache keys on weight + spacing (`UI._font`), because spaced and plain fonts must never mix.

## 4. Icons first
- Thin white line icons (`scripts/line_icons.gd`, `Glass.Ico`). Labels appear only where an icon alone is unclear.
- Buttons are round glass (`RoundBtn`, phone `_GlassApp`). Red number badges sit on the icon.

## 5. Layout
- Every screen is built on a 1920x1080 `Glass.Stage`, scaled to fit and centred (ultrawide screens keep 16:9).
- Use an 8 px grid and even padding. Text always sits fully inside its glass:
  `--uishots` runs `_ui_check` (SAFE: inside the screen; GLASS: inside the pane core).
- Pause: menu column on the left, rotating Tashkent maquette in the centre, "Bugun" diary and the current mission on the right.
- Mission start: letterbox bars, colour seal, spaced title with a cyan underline, metro-style steps, reward glass, HUD hidden.
- Mission done: check seal, rewards appear one by one and then fly to the minimap.

## 6. Motion
- Elements appear in 0.2 s (`T_IN`) with a small rise and staggered by 0.07 s; they leave in 0.12 s.
- No bouncing. Things ease out, then rest.

## 7. Process
- Mockup first (`/tmp/mock/gen*.py` sources in `preview/.../manba/`), shown on the real map.
- After building, capture the screens with `--uishots` (UI_ONLY=names) at quality 3 and compare them against the mockup.
- Anti-aliasing stays at maximum in every preset.
