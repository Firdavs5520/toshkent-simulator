---
name: ts-godot-ci
description: Set up GitHub Actions CI for the Godot 4.7 game - headless import, script parse check, GdUnit4 or custom autotest run, Windows export of the single exe, artifact upload, caching the Godot binary and export templates, size checks, and publishing to the updates branch. Use when adding automated builds or tests, or when a build broke only on export.
---

# CI for Toshkent Simulator (GitHub Actions)

Facts from the project: Godot 4.7, export preset "Windows Desktop" with embedded PCK, non-resource
data files must be in `include_filter` (v0.9.0 bug), test of an exported exe:
`godot --headless --main-pack build/ToshkentSimulator.exe -- --autotest`. Updates are published by
`tools/publish_update.sh` to the orphan `updates` branch.

## Workflow sketch (`.github/workflows/build.yml`)
```yaml
name: build
on: { push: { branches: [main] }, pull_request: {} }
jobs:
  build:
    runs-on: ubuntu-latest
    env: { GODOT_VERSION: "4.7" }
    steps:
      - uses: actions/checkout@v4
        with: { lfs: true }
      - name: Cache Godot
        uses: actions/cache@v4
        with:
          path: ~/godot
          key: godot-${{ env.GODOT_VERSION }}
      - name: Get Godot + templates
        run: |
          mkdir -p ~/godot && cd ~/godot
          [ -f godot ] || { curl -sSLo g.zip "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" && unzip -q g.zip && mv Godot_v*_linux.x86_64 godot; }
          [ -f t.tpz ] || curl -sSLo t.tpz "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
          mkdir -p ~/.local/share/godot/export_templates/${GODOT_VERSION}.stable
          unzip -qo t.tpz -d /tmp/tpl && mv /tmp/tpl/templates/* ~/.local/share/godot/export_templates/${GODOT_VERSION}.stable/
      - name: Import
        run: ~/godot/godot --headless --import --path . || true
      - name: Parse check
        run: ~/godot/godot --headless --path . --check-only -s res://scripts/main.gd
      - name: Export Windows
        run: mkdir -p build && ~/godot/godot --headless --path . --export-release "Windows Desktop" build/ToshkentSimulator.exe
      - name: Smoke test exported pack
        run: timeout 300 ~/godot/godot --headless --main-pack build/ToshkentSimulator.exe -- --autotest
      - name: Size gate
        run: test $(stat -c%s build/ToshkentSimulator.exe) -lt 100000000
      - uses: actions/upload-artifact@v4
        with: { name: ToshkentSimulator-exe, path: build/ToshkentSimulator.exe, retention-days: 7 }
```
Notes:
- Windows export from Linux works (templates include Windows); rcedit for icon/version needs Wine
  or is skipped (set `application/modify_resources=false` in CI, or run that job on
  `windows-latest`).
- Pin action versions; review third-party actions (see `gha-security-review`).
- The smoke test must exit with a non-zero code on failure: make `--autotest` call
  `get_tree().quit(1)` on any error.
- Publishing to `updates` from CI needs `contents: write` permission and runs only on tags
  (`on: push: tags: ['v*']`). Keep the manual script as the fallback.

## Tests
- Unit tests for pure logic (economy, wanted level, save migration) with GdUnit4 in `tests/unit`
  (command in CLAUDE.md coding standards).
- Scene smoke tests: `--autotest`, `--lifeshots`, `--osmshots` already exist; run the fastest one on
  every PR, the screenshot ones nightly.

## Sources
- Godot docs: Command line tutorial (--headless, --export-release, --check-only, --main-pack), Exporting for Windows
- GitHub Actions docs: actions/cache, upload-artifact, permissions
- Godot builds repository release asset names (verified 4.7-stable linux zip download)
