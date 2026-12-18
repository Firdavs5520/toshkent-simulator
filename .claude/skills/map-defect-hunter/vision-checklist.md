# Vision checklist: every shot, every time

Go through **every item on every shot**. Open the image with the Read tool at full size; a thumbnail misses
thin poles and kerb gaps. For each hit write one entry into `vision.json` (format in SKILL.md).
"Looks fine" is not an answer: name the items you checked and say which you **could not judge** from this
shot (too far, too dark, angle). Those go in the report as NOT ASSESSED, never as clean.

The general part (A, E, F) is adapted from the `visual-qa` static prompt of
[htdt/godogen](https://github.com/htdt/godogen) (MIT, LICENSE.upstream). B to D are this project's own,
taken from Firdavs's real complaints (12-14 to 12-18), so each one has been seen at least once in a shipped build.

## A. Grounding and placement
1. Anything floating: a house, kiosk, bench, bin, tree, pole, fence, car. Look for light under the base and a shadow that does not touch.
2. Anything sunk: a door below the ground, a bench with no legs, a building whose ground floor is cut by the terrain.
3. Objects inside each other: tree through a roof, pole through a car, fence through a wall, two houses merged.
4. Objects in impossible places: a pole, tree, bench or box on the carriageway, a lamp in the middle of a field, grass growing on asphalt or paving.
5. Grid or copy-paste placement: identical houses, trees or poles in a perfect row at equal spacing. Rule from 12-17: nothing in the city is identical or perfect.

## B. Roads, kerbs, sidewalks, junctions (map thread)
6. Kerb or sidewalk that stops for no reason (no side street, no driveway), or steps in width.
7. Junction asphalt patch in a different colour or texture from the arms.
8. Median or island that pokes into the junction or the crossing carriageway (the "wedge").
9. Markings: zebra dots or broken stripes, lanes that do not match the road, markings over a junction.
10. Road edge gaps: ground or sand showing between the carriageway and the kerb; road ribbons flickering (z-fighting).
11. Too many poles: a pole every few metres, poles in empty land, poles not lined up with the kerb.
12. Leaning verticals: a pole that leans in the **middle** of the frame is a real tilt (perspective only bends the edges at wide FOV). Note the FOV if it is the edge.

## C. Buildings and landmarks (buildings thread)
13. Hollow house: you can see inside, missing roof, missing wall, back faces.
14. Ghost boxes: grey or white boxes on roofs, in yards, on the horizon, with no windows or texture.
15. Facades: stretched or blurry texture, the same window strip on every house, windows cut by a corner.
16. Building height or style wrong for the district (Chilonzor panel blocks, old-city one-storey mahalla houses, mosques with real domes).
17. Shadow: shaded side lit flat, no contact shadow at the base, shadows that float.

## D. Ground, nature, water (map thread)
18. Smeared or stretched strip of green or brown (texture stretched along one axis).
19. Lone fence or wall segment that encloses nothing.
20. Bare patches, sand everywhere, grass with a hard straight edge, water too pale or sky blue.
21. Trees: all the same, floating crowns, trunks in walls, no variety in height and species.

## E. Rendering
22. Z-fighting (striped flicker where two surfaces overlap), magenta or checkerboard textures, default grey material.
23. Black holes (missing faces or light leak), bright light through solid walls.
24. Pop-in or missing LOD: a building visible near and missing far, or a low-poly box close to the camera.
25. Sky, fog and haze: white band at the horizon, fog colour that does not match the sky, banding.

## F. Logic and leftovers
26. Scale: doors too small, cars bigger than houses, people the size of children.
27. Debug leftovers: collision boxes, nav lines, gizmos, test text, HUD "Faqat xarita · qatlam 1-2" or any layer note.
28. Brand marks or real logos anywhere (Chevrolet bow-tie, store logos): legal rule, always KATTA.

## Severity
- **KATTA (3)**: Firdavs sees it in the first minute, or it breaks a rule (floating, hollow, logo, layer missing).
- **o'rta (2)**: visible when you look, ugly at pedestrian level.
- **mayda (1)**: only in a close or aerial shot.

## Owner
roads/kerbs/poles/ground/trees/water = `map`; houses/landmarks/roof boxes/facades = `buildings`;
sky/light/shadow/fog/camera/FOV = `wow`; layers/settings/HUD text/build = `game`.
