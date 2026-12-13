# Third-party skills

Added 2026-12-13 after review (no hooks, no status lines, no prompt-injection text; network calls only to the
services each skill is about: OpenStreetMap, ElevenLabs, Poly Haven, Wikimedia Commons, GitHub raw for Godot docs/models).
Images, demo videos and test fixtures were stripped to keep the repo small. Each folder keeps the upstream
licence as `LICENSE.upstream`. Some skills were renamed with a prefix to avoid name clashes
(`gp-` = GodotPrompter, `emil-` = Emil Kowalski, `elevenlabs-` = official ElevenLabs).

Notes:
- EL4CTEO Godot skills target Godot 4.8; this project is on 4.7, so check API availability.
- `audiogen` and `elevenlabs-*` need an `ELEVENLABS_API_KEY` (paid credits). `audiogen` pre-approves running its own script only.
- `city-3d` asks for photos in its loop; for this project skip that step (owner wants no manual work).

| Skill | Source | Licence |
|---|---|---|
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
| `godot-open-world` | [thedivergentai/gd-agentic-skills](https://github.com/thedivergentai/gd-agentic-skills) | MIT |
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
