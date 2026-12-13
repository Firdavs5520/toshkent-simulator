---
name: ts-large-assets
description: Manage big game files in a GitHub-hosted Godot project - the 100 MB file limit and 50 MB warning, Git LFS quotas, splitting update zips, keeping .glb/.fbx/textures out of git history, asset folders outside the repo, import cache, and shrinking the build. Use when a push is rejected for size, the repo is getting slow, or the update zip is near 50-100 MB.
---

# Large assets and GitHub limits

Facts: GitHub blocks files > 100 MB, warns at > 50 MB; the update zip was 50.4 MB at v0.6.0. Assets
(models, animations) live in `/mnt/project-files/toshkent-simulator/assets/`; the device file
transfer limit is 25 MB per file (split big files).

## Rules
1. **Never commit build outputs** (`build/`, `*.exe`, `*.zip`, `.godot/`) to main. Check
   `.gitignore`.
2. Source art (`.blend`, `.fbx`, raw `.wav`, 4K textures) stays outside git or in Git LFS. Only the
   game-ready `.glb` (Draco off, textures <= 1024-2048) and `.ogg` go into the repo.
3. Git LFS on GitHub: free quota is small (check current numbers on GitHub's billing docs before
   relying on it: storage and monthly bandwidth are limited, and every CI checkout with `lfs: true`
   spends bandwidth). If you use it: `git lfs track "*.glb" "*.ogg" "*.png"` before the first commit
   of those files; it does not move history by itself.
4. If a big file got into history, removing it needs a history rewrite (`git filter-repo`): that
   is a force-push on main and must be agreed with the owner first.

## Update packages
- Updater downloads parts (`_next_part()` in `scripts/updater.gd`) and checks the SHA-256 of the
  final exe. Keep each part < 45 MB so GitHub never warns, and the manifest lists parts + hashes.
- Shrink the exe: textures VRAM-compressed with size limit, remove unused assets (export filter
  "export selected resources" or exclude folders like `tools/`, `production/`, `.claude/`), audio as
  Ogg Vorbis q4-5, meshes with LOD generated at import.
- Consider a separate "content pack" PCK downloaded once (`ProjectSettings.load_resource_pack`) so
  code updates stay small. Verify its hash before loading.

## Checks to automate
- Pre-push script: fail if any staged file > 45 MB.
- CI size gate on the exe (see `ts-godot-ci`).
- Monthly: list the 30 largest files in the repo (`git ls-files -z | xargs -0 du -h | sort -h | tail -30`).

## Sources
- GitHub docs: "About large files on GitHub", "About Git Large File Storage", LFS billing
- Godot docs: Exporting packs, patches and mods (load_resource_pack), Import settings (VRAM compression, size limit)
