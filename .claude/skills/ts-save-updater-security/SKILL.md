---
name: ts-save-updater-security
description: Harden save files and the self-updater of an offline Godot 4.7 game - safe save formats (no object deserialisation), key whitelists and type checks, atomic writes and backups, version migration, optional tamper detection, HTTPS-only update manifest, signed manifests (RSA via Crypto), hash checks, rollback, and safe exe replacement. Use when touching game_state.gd save/load or updater.gd.
---

# Save files and updater security

Offline single-player: cheating your own save is fine. What must never happen is a **downloaded or
shared save file running code**, or a **hijacked update** installing malware.

## Saves: findings in this project (check before changing)
- `scripts/game_state.gd` saves with `ConfigFile` to `user://slotN.cfg` (+ `.bak`, temp then
  rename: good, atomic).
- Risk 1: `ConfigFile.load()` parses Godot variant syntax. Verified on Godot 4.7: a value written
  as `Resource("res://...")` makes `load()` try to **load that resource**. A crafted save can point
  to a resource or script.
- Risk 2: `load_slot()` does `set(k, cf.get_value("g", k))` for **every key in the file**. A crafted
  key such as `script` or any engine property can be set on the node.
- Fix:
  1. Whitelist: only keys in the same list `save()` writes (keep one shared `const SAVE_KEYS`).
  2. Type check each value against the default's type (`typeof(get(k)) == typeof(v)`), and reject
     any `TYPE_OBJECT` anywhere inside arrays/dictionaries (walk recursively).
  3. Better: switch to JSON (`JSON.stringify` / `JSON.parse_string`, no objects possible) or
     `FileAccess.store_var(v, false)` / `get_var(false)` (the `false` = objects not allowed). Convert
     Vector3/Color to arrays yourself.
  4. Keep `save_ver` and a `migrate(from, to)` function; unknown future versions load read-only.
- Optional tamper flag (not security, just for achievements): HMAC of the JSON with a key in the
  exe (`Crypto.hmac_digest(HashingContext.HASH_SHA256, key, data)`); mismatch disables
  achievements, never the save.

## Updater: findings
- `scripts/updater.gd` reads `latest.json` from raw.githubusercontent (HTTPS) and verifies the exe
  SHA-256 from that same manifest. If the manifest source is compromised, the hash is too.
- Fix (strong, cheap): **sign the manifest**.
  - Offline, once: `Crypto.generate_rsa(3072)` -> save private key outside the repo (owner's PC /
    CI secret); embed the public key PEM in the game as a const.
  - Publish: `sig = crypto.sign(HashingContext.HASH_SHA256, sha256(manifest_bytes), private_key)`,
    upload `latest.json.sig` (base64).
  - Client: download both, `crypto.verify(HASH_SHA256, sha256(manifest_bytes), sig, public_key)`;
    refuse if false. Then check version is newer (no downgrade), then the exe hash.
- Only `https://` URLs from an allow-list of hosts (raw.githubusercontent.com, github.com
  release assets); reject redirects to other hosts.
- Keep `.old.exe` for one start so a broken update can roll back (start flag file: if the new
  version crashes twice on start, restore `.old`).
- Never run a downloaded `.bat` or extra exe; only replace the game exe itself.

## Tests
Unit tests (tests/unit/save): unknown key ignored, object value rejected, wrong type rejected,
migration v1->v2, corrupt main file falls back to `.bak`. Updater: bad signature refused, older
version refused, hash mismatch refused.

## Sources
- Godot docs: ConfigFile, FileAccess.get_var(allow_objects), JSON, Crypto (sign/verify/hmac_digest), HashingContext
- Godot 4.7 behaviour of ConfigFile with Resource() values verified headless for this skill
- OWASP: Deserialization Cheat Sheet; TUF (The Update Framework) design principles
