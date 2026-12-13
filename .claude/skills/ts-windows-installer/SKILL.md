---
name: ts-windows-installer
description: Ship the Windows build safely - single exe vs installer (Inno Setup / NSIS), Start-menu and desktop shortcuts, install folder outside Documents (Controlled Folder Access), uninstaller, code signing (Authenticode, certificates, Azure Trusted Signing), SmartScreen reputation, and avoiding antivirus false positives for a self-updating Godot exe. Use when players get "Windows protected your PC", antivirus deletes the exe, or you build an installer.
---

# Windows installer, signing and antivirus

Facts from this project: the user's PC has Windows Controlled Folder Access blocking Documents and
Desktop; the game was placed in Downloads. `export_presets.cfg` has `codesign/enable=false`. The
updater replaces its own exe and restarts (pattern AV engines look at closely). `tools/installer/`
exists.

## Install location
- Install per-user to `%LOCALAPPDATA%\Programs\ToshkentSimulator` (no admin, not blocked by
  Controlled Folder Access, writable by the updater). Saves stay in Godot's `user://`
  (`%APPDATA%\Godot\app_userdata\...` or the custom user dir name).
- Never write next to the exe in Program Files (needs admin, updater fails).

## Installer
- Inno Setup (free, simple script) or NSIS. Must: shortcuts, uninstaller entry (Apps & features),
  version info, icon, optional "launch now". No bundled extras, no silent downloads.
- Keep the installer and the exe both signed (below).

## Code signing
- Unsigned exes trigger SmartScreen "Windows protected your PC" and are flagged more by AV.
- Options (check current prices and rules before buying):
  - Standard OV code-signing certificate (now issued on a hardware token / cloud HSM).
  - EV certificate: historically instant SmartScreen reputation; Microsoft changed this in 2024, so
    reputation still builds over time.
  - Microsoft Trusted Signing (Azure): low monthly cost, identity validation required, availability
    by country is limited - check whether Uzbekistan-based individuals can enrol.
- Sign with `signtool sign /fd SHA256 /tr <timestamp-url> /td SHA256 file.exe`, always timestamp.
- Godot can call signtool during export (`codesign/*` options in the Windows preset) on a Windows
  machine.

## Antivirus false positives
- Do: sign; keep the same publisher name; include version info (company, product, file version);
  do not pack/obfuscate the exe (no UPX); download updates over HTTPS from one stable host; verify
  hashes; keep the updater's behaviour simple (download to temp, verify, rename, restart).
- Submit false positives: Microsoft Defender (Security Intelligence submission portal), plus vendor
  forms for others. Use VirusTotal to see which engines flag it (uploading shares the file with
  vendors: fine for a public build, never for private builds).
- Embedded PCK in exe is normal for Godot, but some engines flag large unsigned exes; a separate
  `.pck` next to the exe is an option if one engine keeps flagging.

## Sources
- Microsoft docs: SmartScreen reputation, SignTool, Trusted Signing, Controlled folder access
- Godot docs: Exporting for Windows (code signing, rcedit)
- Inno Setup and NSIS documentation
