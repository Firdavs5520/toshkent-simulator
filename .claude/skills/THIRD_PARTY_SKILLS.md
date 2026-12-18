# Third-party skills (280) + project-written skills (27)

Added 2026-12-13 after review (no hooks, no status lines, no prompt-injection text; network calls only to the
services each skill is about: OpenStreetMap, ElevenLabs, Poly Haven, Wikimedia Commons, GitHub raw for Godot docs/models).
Images, demo videos and test fixtures were stripped to keep the repo small. Each folder keeps the upstream
licence as `LICENSE.upstream`. Some skills were renamed with a prefix to avoid name clashes
(`gp-` = GodotPrompter, `emil-` = Emil Kowalski, `elevenlabs-` = official ElevenLabs).

Notes:
- EL4CTEO Godot skills target Godot 4.8; this project is on 4.7, so check API availability.
- `audiogen` and `elevenlabs-*` need an `ELEVENLABS_API_KEY` (paid credits). `audiogen` pre-approves running its own script only.
- `scenario-godot-*` (Godot 4.7, very detailed) mention the Scenario MCP for sibling skills; they work without it. `scenario-godot-expert/scripts/gd_live.py` can write a project-local `.mcp.json` for a Godot editor MCP only when called explicitly.
- `steam-publish` and `sfxmint` come via sickn33/agentic-awesome-skills; `sfxmint` calls a keyless CC0 sound API. `allowed-tools` lines were removed from the AlterLab skills.
- Map round (2026-12-13): OSM/GIS skills (`open-map-stack`, `geomaster`, `geopandas`, `geospatial-*`, `city2graph`, `spatial-sql`) call public OSM/Overpass and GIS services only when their scripts are run; `city2graph` text comes via sickn33 from c2g-dev/city2graph. `allowed-tools` lines removed.
- Audio and opening round (2026-12-13): `om-*` = omer-metin/skills-for-antigravity (Apache-2.0), `al-*` = AlterLab GameForge, `gds-*` = gamedev-skills/awesome-gamedev-agent-skills. `midi-synth` and `audio-to-midi` pip-install their Python packages on first run; `voxcpm-local-voice` installs VoxCPM from PyPI. `allowed-tools` lines removed.
- `city-3d` asks for photos in its loop; for this project skip that step (owner wants no manual work).

| Skill | Source | Licence |
|---|---|---|
| `map-defect-hunter` (vision checklist A, E, F adapted; rest project-written) | [htdt/godogen](https://github.com/htdt/godogen) `visual-qa` static prompt, commit 144dba5 | MIT |
| `ai-voice-lines` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `app-store-screenshots` | [ParthJadhav/app-store-screenshots](https://github.com/ParthJadhav/app-store-screenshots) | MIT |
| `attack-token-queue` | [gdfsdjj145/awesome-game-skill](https://github.com/gdfsdjj145/awesome-game-skill) | CC0 |
| `audio-soundcheck` | [liuchong110/soundcheck](https://github.com/liuchong110/soundcheck) | MIT |
| `audiogen` | [zeveck/audiogen](https://github.com/zeveck/audiogen) | MIT (README) |
| `blender-animation` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-asset-qa` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-character-rigging` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-core` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-environment-kits` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-export-pipelines` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-facial-shapekeys` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-game-kit` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `blender-game-optimization` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-hardsurface-modeling` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-image-to-3d` | [majidmanzarpour/blender-game-skills](https://github.com/majidmanzarpour/blender-game-skills) | MIT |
| `blender-interchange-qa` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-lod-pipeline` | [arjun988/blender-skills](https://github.com/arjun988/blender-skills) | MIT |
| `blender-pbr-materials` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-pipeline-automation` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-retopology-uv` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-scene-setup` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-texture-baking` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-texturing` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-vehicle-artist` | [arjun988/blender-skills](https://github.com/arjun988/blender-skills) | MIT |
| `blender-workflow-recipes` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `canvas-design` | [anthropics/skills](https://github.com/anthropics/skills) | Apache-2.0 |
| `cc0-asset-sourcing` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `city-3d` | [ildargiv/city3d-skill](https://github.com/ildargiv/city3d-skill) | MIT |
| `elevenlabs-music` | [elevenlabs/skills](https://github.com/elevenlabs/skills) | MIT |
| `elevenlabs-sound-effects` | [elevenlabs/skills](https://github.com/elevenlabs/skills) | MIT |
| `elevenlabs-text-to-speech` | [elevenlabs/skills](https://github.com/elevenlabs/skills) | MIT |
| `emil-animation-vocabulary` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-apple-design` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-break-ui` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-choreograph` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-design-eng` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-learn-taste` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `emil-review-animations` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT |
| `free-game-audio` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `frontend-design` | [anthropics/skills](https://github.com/anthropics/skills) | Apache-2.0 |
| `frustum-culling` | [gdfsdjj145/awesome-game-skill](https://github.com/gdfsdjj145/awesome-game-skill) | CC0 |
| `game-analysis` | [apetrovCode/game-design-skills](https://github.com/apetrovCode/game-design-skills) | MIT |
| `game-art-style` | [homkathon/awesome-opus-game-art-styles](https://github.com/homkathon/awesome-opus-game-art-styles) | CC0 |
| `game-dev-work-orders` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `game-enemy-ai` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `game-feel-ui` | [e-fiuza/game-feel-ui](https://github.com/e-fiuza/game-feel-ui) | MIT |
| `game-key-art` | [Maimuzamilhu/claude-code-gamedev-pipeline](https://github.com/Maimuzamilhu/claude-code-gamedev-pipeline) | MIT |
| `game-localization` | [Maled1kt/Game-Localization](https://github.com/Maled1kt/Game-Localization) | MIT |
| `game-redesign` | [apetrovCode/game-design-skills](https://github.com/apetrovCode/game-design-skills) | MIT |
| `glass-game-hud` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `godot-3d` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-addons` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-animation` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-architecture` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-audio` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-core` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-export-platforms` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-game-feel` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-gdscript` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-input` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-narrative` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-navigation-ai` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-performance` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-physics` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-procedural` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-shaders-vfx` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-testing-debug` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `godot-ui` | [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) | MIT |
| `gp-beehave` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-camera-system` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-component-system` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-dialogue-manager` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-dialogue-system` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-event-bus` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-godot-code-review` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-hud-system` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-inventory-system` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-limboai` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-math-essentials` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-mobile-development` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-multithreading` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-phantom-camera` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-player-controller` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-resource-pattern` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-responsive-ui` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-save-load` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-state-machine` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-tween-animation` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `image-to-3d-rebuild` | [undeadpickle/image-to-3d-rebuild](https://github.com/undeadpickle/image-to-3d-rebuild) | MIT |
| `keyframe-coach` | [Guilherme-M-Mateus/keyframe-coach](https://github.com/Guilherme-M-Mateus/keyframe-coach) | MIT |
| `leash-aggro-reset` | [gdfsdjj145/awesome-game-skill](https://github.com/gdfsdjj145/awesome-game-skill) | CC0 |
| `mobile-game-specs` | [Suleiman700/claude-mobile-game-specs](https://github.com/Suleiman700/claude-mobile-game-specs) | MIT |
| `non-railroaded-tutorial` | [gdfsdjj145/awesome-game-skill](https://github.com/gdfsdjj145/awesome-game-skill) | CC0 |
| `sfx-from-code` | [latentastronaut/la-sfx-skill](https://github.com/latentastronaut/la-sfx-skill) | MIT |
| `skill-creator` | [anthropics/skills](https://github.com/anthropics/skills) | Apache-2.0 |
| `sound-ear` | [thetoyosibello/claude-sound-ear](https://github.com/thetoyosibello/claude-sound-ear) | MIT |
| `wayfinder-hud` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `accessibility-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `ai-behavior-patterns` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `animation-state-patterns` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `car-garage-tuning` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `character-selector` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `cinematic-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `crash-triage` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `dialogue-content-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `driving-town-layout` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `economy-balancing` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `game-accessibility-specialist` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `game-analytics-setup` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `game-audio-feedback` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `game-feel-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `game-foley` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `game-landscape-textures` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `game-market-research` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `image-to-rigged-character` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `input-abstraction` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `lens-raindrops` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `level-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `lighting-lod-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `materials-shading-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `memory-budgeting` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `modular-buildings` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `narrative-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `onboarding-tutorial-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `performance-budgeting` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `physics-gameplay-patterns` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `playtest-analysis` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `progression-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `qa-test-matrix` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `quest-design` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `realistic-game-interiors` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `rigging-skinning-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `scenario-blender-export` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-blender-previs-storyboard` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-blender-retopology` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-3d-world` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-animation` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-architecture` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-audio` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-expert` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-gameplay` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-performance-export` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-pipeline-automation` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-rendering-lighting` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-shaders` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-ui` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `scenario-godot-vfx` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `sfxmint` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `steam-publish` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `store-submission` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `telemetry-instrumentation` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `tune-enemy-ai` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `ui-animation-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `ui-hud-patterns` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `vfx-pipeline` | [MRCalderon3D/everything-game-dev-code](https://github.com/MRCalderon3D/everything-game-dev-code) | MIT |
| `vl-godot-47-migration` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `vl-godot-headless-workflow` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `vl-godot-i18n` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `vl-godot-inventory-economy` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `vl-godot-save-systems` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `vl-godot-state-management` | [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) | MIT |
| `blender-environment-artist` | [arjun988/blender-skills](https://github.com/arjun988/blender-skills) | MIT |
| `blender-geometry-nodes` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `blender-procedural-modeling` | [arjun988/blender-skills](https://github.com/arjun988/blender-skills) | MIT |
| `blender-time-of-day` | [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | MIT |
| `city2graph` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `district-from-road-layout` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `game-map-editor` | [MengTo/skills](https://github.com/MengTo/skills) | MIT |
| `geomaster` | [k-dense-ai/scientific-agent-skills](https://github.com/k-dense-ai/scientific-agent-skills) | MIT |
| `geopandas` | [k-dense-ai/scientific-agent-skills](https://github.com/k-dense-ai/scientific-agent-skills) | MIT |
| `geospatial-data-discovery` | [jaakla/openmapstack-skills](https://github.com/jaakla/openmapstack-skills) | MIT |
| `geospatial-data-pipeline` | [curiositech/some_claude_skills](https://github.com/curiositech/some_claude_skills) | MIT |
| `geospatial-python` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `gp-ai-navigation` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `gp-procedural-generation` | [jame581/GodotPrompter](https://github.com/jame581/GodotPrompter) | MIT |
| `open-map-stack` | [jaakla/openmapstack-skills](https://github.com/jaakla/openmapstack-skills) | MIT |
| `scenario-blender-geometry-nodes` | [scenario-labs/skills](https://github.com/scenario-labs/skills) | MIT |
| `spatial-sql` | [jaakla/openmapstack-skills](https://github.com/jaakla/openmapstack-skills) | MIT |
| `al-game-audio-director` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `al-game-design-review` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `al-game-designer` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `al-game-narrative-director` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `al-game-playtest` | [AlterLab-IEU/AlterLab_GameForge](https://github.com/AlterLab-IEU/AlterLab_GameForge) | MIT |
| `app-onboarding-optimization` | [appeeky/aso-skills](https://github.com/appeeky/aso-skills) | MIT |
| `app-retention-optimization` | [appeeky/aso-skills](https://github.com/appeeky/aso-skills) | MIT |
| `audio-to-midi` | [maystudios/claude-skills](https://github.com/maystudios/claude-skills) | MIT |
| `character-design-narrative` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `code-soundtrack` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `elevenlabs-voice-isolator` | [elevenlabs/skills](https://github.com/elevenlabs/skills) | MIT |
| `game-design-fundamentals` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `game-quest` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `gds-audio-design` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | Apache-2.0 |
| `gds-dialogue-systems` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | Apache-2.0 |
| `meta-unlock-engine` | [gdfsdjj145/awesome-game-skill](https://github.com/gdfsdjj145/awesome-game-skill) | CC0 |
| `midi-synth` | [maystudios/claude-skills](https://github.com/maystudios/claude-skills) | MIT |
| `om-ai-audio-production` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-ai-music-audio` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-character-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-easter-egg-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-game-ai-behavior` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-game-audio` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-game-design-core` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-game-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-game-ui-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-level-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-mobile-game-dev` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-narrative-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-player-onboarding` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-progression-systems` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-puzzle-design` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-voiceover` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `om-worldbuilding` | [omer-metin/skills-for-antigravity](https://github.com/omer-metin/skills-for-antigravity) | Apache-2.0 |
| `quest-mission-design` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `quest-narrative-coherence` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `skill-progression-trees` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `sound-engineer` | [curiositech/some_claude_skills](https://github.com/curiositech/some_claude_skills) | MIT |
| `story-bible-continuity` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `story-structure-game` | [fcsouza/agent-skills](https://github.com/fcsouza/agent-skills) | MIT |
| `voice-audio-engineer` | [curiositech/some_claude_skills](https://github.com/curiositech/some_claude_skills) | MIT |
| `voiceover-lufs-mastering` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |
| `voxcpm-local-voice` | [sickn33/agentic-awesome-skills](https://github.com/sickn33/agentic-awesome-skills) | MIT |

## Round 5 (2026-12-13): game improvement list 1-25

Third-party (30). `gk-` = gamedev-skills/awesome-gamedev-agent-skills (renamed to avoid clashes). `gdpr-dsgvo-expert` example scripts/assets were removed; `.claude-plugin` manifests removed.

| Skill | Source | Licence |
|---|---|---|
| camera-systems | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| physics-tuning | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| game-ai | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| ai-behavior-trees-utility-ai | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| input-systems | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-game-feel | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-performance-optimization | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-save-systems | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-shooter-design | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-shader-programming | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-audio-design | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| gk-game-ui-ux | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 |
| touch-input-handling | bullish0x/GameStudio | MIT |
| mobile-performance | bullish0x/GameStudio | MIT |
| battery-optimization | bullish0x/GameStudio | MIT |
| health-combat-system | bullish0x/GameStudio | MIT |
| spawn-system | bullish0x/GameStudio | MIT |
| ci-cd-game | fcsouza/agent-skills | MIT |
| game-balance | fcsouza/agent-skills | MIT |
| game-review | fcsouza/agent-skills | MIT |
| github-actions-pipeline-builder | curiositech/some_claude_skills | MIT |
| github-actions-debugger | sickn33/agentic-awesome-skills | MIT |
| gha-security-review | popey/claude-code-skills | MIT |
| privacy-by-design | popey/claude-code-skills | MIT |
| gdpr-dsgvo-expert | davila7/claude-code-templates | MIT |
| legal-advisor | popey/claude-code-skills | MIT |
| dependency-management | curiositech/some_claude_skills | MIT |
| bot-developer | curiositech/some_claude_skills | MIT |
| discord-bot-architect | davila7/claude-code-templates | MIT |
| telegram-bot-builder | davila7/claude-code-templates | MIT |

### Project-written skills (`ts-`)

No good public skill existed for these, so they were written for this project from Godot docs, papers and talks (each SKILL.md lists its sources). Godot 4.7 class names and properties were checked headless with ClassDB. Same licence as the project.

| Skill | List item |
|---|---|
| ts-vehicle-physics | 1 |
| ts-police-wanted | 2 |
| ts-combat-feel | 3 |
| ts-ragdoll | 4 |
| ts-chase-camera | 5 |
| ts-crowd-simulation | 6 |
| ts-traffic-ai | 7 |
| ts-weather-daynight | 8 |
| ts-cinematic-look | 9 |
| ts-water | 10 |
| ts-facial-lipsync | 11 |
| ts-cloth-hair | 12 |
| ts-photo-mode | 13 |
| ts-uzbek-writing | 14 |
| ts-voice-direction | 15 |
| ts-mobile-touch | 16 |
| ts-gamepad | 17 |
| ts-godot-ci | 18 |
| ts-large-assets | 19 |
| ts-windows-installer | 20 |
| ts-save-updater-security | 21 |
| ts-legal-ip | 22 |
| ts-age-rating-store | 23 |
| ts-crash-privacy | 24 |
| ts-community-feedback | 25 |
| ts-open-world-streaming | extra |
| ts-ingame-radio | extra |

## Round 2026-12-14 (thread "Find 200 tools and skills")

Picked from verified skill repos after a scan: no hooks, no hidden network calls (`skill-security-auditor` clones a repo only when given a URL), `allowed-tools` lines removed, logos and openai.yaml dropped. `executing-plans` and `game-developer` were left out (missing sibling skill / Unity-Unreal only).

| Skill | Source | Licence |
|---|---|---|
| `systematic-debugging` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `test-driven-development` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `writing-plans` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `verification-before-completion` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `requesting-code-review` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `receiving-code-review` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |
| `godot-gdscript-patterns` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `debugging-strategies` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `python-performance-optimization` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `python-testing-patterns` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `bash-defensive-patterns` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `github-actions-templates` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `secrets-management` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `postmortem-writing` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `stride-analysis-patterns` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `code-review-excellence` | [wshobson/agents](https://github.com/wshobson/agents) | MIT |
| `cpp-pro` | [Jeffallan/claude-skills](https://github.com/Jeffallan/claude-skills) | MIT |
| `debugging-wizard` | [Jeffallan/claude-skills](https://github.com/Jeffallan/claude-skills) | MIT |
| `test-master` | [Jeffallan/claude-skills](https://github.com/Jeffallan/claude-skills) | MIT |
| `find-bugs` | [getsentry/skills](https://github.com/getsentry/skills) | Apache-2.0 |
| `skill-scanner` | [getsentry/skills](https://github.com/getsentry/skills) | Apache-2.0 |
| `sharp-edges` | [trailofbits/skills](https://github.com/trailofbits/skills) | CC-BY-SA-4.0 |
| `differential-review` | [trailofbits/skills](https://github.com/trailofbits/skills) | CC-BY-SA-4.0 |
| `property-based-testing` | [trailofbits/skills](https://github.com/trailofbits/skills) | CC-BY-SA-4.0 |
| `agentic-actions-auditor` | [trailofbits/skills](https://github.com/trailofbits/skills) | CC-BY-SA-4.0 |
| `performance-profiler` | [alirezarezvani/claude-skills](https://github.com/alirezarezvani/claude-skills) | MIT |
| `i18n-localization` | [alirezarezvani/claude-skills](https://github.com/alirezarezvani/claude-skills) | MIT |
| `skill-security-auditor` | [alirezarezvani/claude-skills](https://github.com/alirezarezvani/claude-skills) | MIT |
| `security-threat-model` | [openai/skills](https://github.com/openai/skills) | Apache-2.0 |
| `security-best-practices` | [openai/skills](https://github.com/openai/skills) | Apache-2.0 |
