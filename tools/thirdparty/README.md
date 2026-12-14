# Third-party tools (243 verified items)

Source list: `/mnt/project-files/toshkent-simulator/design/skills-200.md` (Uzbek, numbered 1-243), approved by the
owner 2026-12-14 ("hammasini qo'sh"). Every repo was checked to exist and its LICENSE was read.

- `manifest.tsv`: number, repo, **pinned commit**, licence, mark, kind, status, owning thread, use, note, pip name.
- `fetch.sh`: clones a repo at its pinned commit into `vendor/` (git-ignored; `tools/` has `.gdignore`, so Godot
  never imports or exports it). `fetch.sh --list`, `fetch.sh --kind godot-addon`, `fetch.sh --owner map`, `fetch.sh owner/repo`.
- `requirements-{map,audio,qa}.txt`: pinned PyPI versions of the Python tools.

## Rules
1. Nothing here ships in the game by itself. A thread integrates an addon by copying its `addons/<name>` into the
   project, enabling it, and proving it in game (screenshots, autotest, no hitch over 50 ms) in its own PR.
   Add a CREDITS line only for what ships.
2. GPL/AGPL/LGPL/EPL items (`note` says so) are build or asset tools only. Never copy their code into the game.
3. GDExtension addons (Terrain3D, sqlite, debug_draw_3d, LimboAI, GodotIK, geodot, Grass/Ocean) need Windows
   binaries from the upstream release for that pinned version, or a local build. Check the size and the hitch rule.
4. `status`: `fetch` = usable now; `later` = mobile/Steam/optional; `on-demand` = MCP server, never auto-enabled
   (no `.mcp.json` in repo; it would download packages); `reference` = catalog or sample; `skills-added` = chosen
   skills are in `.claude/skills` (see THIRD_PARTY_SKILLS.md); `skip` = not allowed (reason in `note`).
5. Skipped (15): non-commercial models/data (audiocraft, F5-TTS, Ubisoft LaForge, motion-diffusion-model, XTTS),
   restricted model licences (stable-audio-tools, Hunyuan3D-2), C#-only (godot-ink, YarnSpinner-Godot, ink, inky),
   Godot 3 only (Waterways), no licence (bfxr), paid/conditional (FMOD; Steam Audio is the free choice),
   plugin with hooks that duplicates our skills (compound-engineering).

## Which thread uses what (owner column)
- map: osm2streets, osm2lanes, osmnx/pyrosm/pyosmium, shapely/geopandas/rasterio/pyproj, Overture, geoBoundaries,
  Terrain3D, godot-road-generator, scatter, spatial_gardener, GodotGrass, GodotOceanWaves, PMTiles/tippecanoe (minimap),
  OSRM/Valhalla (GPS), SUMO/CityFlow (traffic tuning), Menge/RVO2/steering (crowds), pvlib (sun), adhan-js (azon times).
- buildings: Blender glTF IO, meshoptimizer/gltfpack, glTF-Transform, basis_universal/KTX2, xatlas, instant-meshes,
  godot-imposter, material-maker, building_tools, ez-tree, WFC, CGAL/polyskel (roofs), streets-gl (reference), Sky3D,
  SunshineClouds2, OpenColorIO (LUT), cyclopsLevelBuilder/func_godot (interiors).
- driving: Godot-Advanced-Vehicle (reference), JFA motion blur, destruction plugin, Starter-Kit-Racing (reference).
- game: Dialogue Manager/Dialogic, gloot, quest-system, statecharts, beehave/LimboAI, phantom-camera, GodotIK,
  Maaack templates (menus, loader, credits), controller_icons, input_helper, lucide/tabler/phosphor icons,
  steam-audio, rhubarb-lip-sync, pyloudnorm, whisper (subtitles), common-voice (CC0 Uzbek voices), ACE-Step.
- everyone (QA/perf): gdtoolkit, gdUnit4, PresentMon/CapFrameX, RenderDoc, Tracy, Perfetto, pixelmatch, gitleaks,
  actionlint, zizmor, osv-scanner, lychee, scancode/licensee/reuse, sentry-godot.
