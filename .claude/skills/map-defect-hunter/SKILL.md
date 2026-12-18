---
name: map-defect-hunter
description: Find every visible defect in the Toshkent Simulator map before anyone calls it ideal - floating or sunk objects, leaning or misplaced poles, kerb gaps, junction colour seams, median wedges, hollow or overlapping houses, white boxes, grass on paving, layer flags - with a numbered report, shots, coordinates and owner thread. Run it before every map, buildings or wow report.
---

# Map defect hunter

Why this exists: Firdavs kept finding defects in shots we had called "ideal" (12-14 to 12-18: floating and
sunk houses, hollow houses, ghost boxes on roofs, white boxes on the horizon, grass on paving, leaning lamp
poles, poles in empty fields, junction patches in other colours, kerbs that end abruptly, median wedges,
smeared green strip, lone fence, map-only build showing only layers 1-2). A report is not allowed to say
"ideal" or score 10/10 until this skill has run on that build and every KATTA item is fixed or explained.

**Never run the game on Firdavs's computers.** Everything here runs in the cloud container.

## What it runs (three layers, all required)

1. **Geometry and data detectors** (`tools/qa/defect_hunt.gd`, Godot headless-with-render) over a grid of
   probe points in the area (default the whole Shayxontohur `city.SHX`, step 260 m):
   - layers: `main.MAP_LAYERS` and `city.layers` below the wanted layer (default 9) -> `qatlam`
   - road graph: sidewalk that appears/disappears along one street (`trotuar_uziladi`), width steps
     (`trotuar_pogona`), mixed kerbs at a junction (`bordyur_chorraha`), median end inside the crossing
     carriageway (`median_chorrahada`), junction class different from an arm = colour seam (`chorraha_rang`),
     long unnamed main roads (`nomsiz_kocha`)
   - OSM buildings: polygon that cannot be triangulated = hollow / roofless (`bino_tomsiz`), terrain drop under
     the footprint > 1.2 m (`bino_qiyalik`), centre on the carriageway (`bino_yolda`), two footprints
     overlapping > 4 m2 (`bino_ustma_ust`)
   - built scene, per instance (MultiMesh and MeshInstance): floating / sunk (reuses `map_tour._floatcheck`),
     poles tilted > 3° (`qiyshiq_ustun`), poles and lamps > 14 m from any road outside plazas/parks
     (`ustun_dalada`), > 10 poles in a 30 m cell (`ustun_zich`), solid props on the carriageway (`yolda_narsa`),
     grass on road or sidewalk (`ot_qoplamada`), surfaces with no material = white/grey box (`materialsiz`),
     the same mesh twice at the same transform = z-fighting (`takror`)
2. **Shots at the highest graphics preset** (standing rule 12-18): quality 3, render scale 1, view distance
   1200, 1600x900, GL. Up to `--dhshots` (default 3) worst of each type, close + top/side view, then the fixed
   tour: 6 places (hazratiimom, chorsu, taxtapul, sebzor, rivier, mahalla) x 4 views (haydovchi, piyoda, yon,
   osmon). Same places as `tools/qa/map_nightly.sh`, so reports compare.
3. **Image checks + your eyes** (`tools/qa/defect_report.py`): pixel checks on every shot (white flat boxes,
   magenta, black holes, smeared strips, empty frame), found spots boxed in red. Then **you** go through
   `vision-checklist.md` on every shot. The pixel checks only catch the obvious; most of Firdavs's
   complaints were found by looking.

## Steps

```bash
cd toshkent-simulator
# 0. Godot 4.7.2 at ~/bin/godot (see .github/workflows for the download URL), then once:
~/bin/godot --headless --path . --import
# 1. hunt (whole SHX ~25-40 min in the cloud; a small area for a quick check)
bash tools/qa/defect_hunt.sh shx
bash tools/qa/defect_hunt.sh hi --dharea=2900,2600,3500,3200 --dhstep=200 --dhshots=4
# 2. read production/qa/defects-<date>-<name>.md and the shots in /mnt/project-files/status/defects/<date>-<name>/
```
3. Read **every** shot with the Read tool and walk `vision-checklist.md`. Write what you find to
   `<share>/vision.json`:
   `[{"shot": "tur_chorsu_piyoda.png", "title": "Kerb ends before the side street", "owner": "map", "sev": 3, "where": "left, 20 m ahead", "info": "..."}]`
   and also the items you could not judge (`"title": "NOT ASSESSED: ...", "sev": 2`).
   Then `python3 -I tools/qa/defect_report.py --merge-vision <share> production/qa/defects-<date>-<name>.md`.
4. Verdict at the top of your message, one of (rank: XATO > TEKSHIRILMAGAN > TOZA):
   - **XATO BOR**: any KATTA item, detector or vision.
   - **TEKSHIRILMAGAN**: no KATTA, but a part did not run (the report's "Qamrov" section lists detectors with
     0 checked items, probes with no tiles, missing shots, or vision items marked NOT ASSESSED).
   - **TOZA**: everything ran and nothing KATTA. Only then may a thread say "ideal".
5. Send each owner thread its own section (the report groups by owner) with the shot paths. Firdavs gets only
   finished results: shots of the found defects (Uzbek, 1-2 lines each), never the raw list.
6. Commit the report `production/qa/defects-*.md` with the fix PR, not separately.

## Who runs it

- **map thread**: before every layer or road report; owns most types.
- **buildings part 2**: before every buildings report; owns `bino_*`, `materialsiz`, roof boxes.
- **wow thread**: before every first-minute report; owns light, sky, fog, camera.
- **game thread**: before publishing an update (gate: no `qatlam`, no `magenta`, no `bosh_kadr`).

## Reading the numbers honestly

- A detector hit is a **candidate**: look at its shot before sending it. A false positive that is sent
  costs trust; tune the detector in `defect_hunt.gd` instead and note it in the report.
- `chorraha_rang` flags arms of another road class meeting a junction; real Tashkent has some, so judge by
  the shot. `ustun_dalada` uses road distance only; plazas, parks, parkings, sports areas are excluded.
- Merged meshes (road ribbons, kerbs, signal poles built into one tile mesh) are not per-object; their
  defects show up only in the graph checks and in the shots. Say so if a type is only covered by vision.
- Something odd right at the frame edge in a low shot (ribbons, a blue or dark blob): check the
  `[dh] near_cam` lines in the log before calling it a map defect. On 12-18 it was the player model
  stuck to the camera; `_hide_hero()` now hides it before every shot.
- To re-shoot a few places fast: `--dhpass=shots --dhshots=0 --dhtour=chorsu,taxtapul` (about 2 min).
- `havoda` on roofs is usually a false positive (roofs have no collider); `ot_qoplamada` only sees the
  baked grass mask, so tufts on asphalt are vision-only for now.

## Files

- `tools/qa/defect_hunt.gd` (detectors, shots; hook `--defecthunt` in `scripts/main.gd`)
- `tools/qa/defect_hunt.sh` (settings at max, run, report)
- `tools/qa/defect_report.py` (pixel checks, report, `--merge-vision`, `--selftest`)
- `vision-checklist.md` (28 items), `LICENSE.upstream` (godogen MIT, for the adapted checklist part)
