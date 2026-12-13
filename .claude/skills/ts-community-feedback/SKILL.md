---
name: ts-community-feedback
description: Build a small player community and feedback loop for an Uzbek indie game - Telegram channel and group, Discord later, playtest builds through the in-game updater, an in-game feedback form that works offline, bug-report templates, patch notes in Uzbek, moderation rules, and turning feedback into roadmap items. Use when planning community channels, collecting playtest feedback or writing update announcements.
---

# Community and feedback

Uzbek players live on **Telegram** (and Instagram). Discord is secondary.

## Channels
- Telegram channel "Toshkent Simulator" (announcements, screenshots, short clips; 2-3 posts a
  week), linked discussion group for comments.
- Telegram group for testers (closed, invite link), with topics: Xatolar (bugs), Takliflar
  (ideas), Skrinshotlar.
- Optional bot (see `telegram-bot-builder`): `/bug` form, `/version`, FAQ. Keep tokens out of the
  repo and the game.
- Discord later for international players.

## In-game feedback (offline-first)
Pause menu > "Fikr bildirish": category, text, optional screenshot (from photo mode), auto-attached
version, settings preset, FPS, location coords. Save to `user://feedback/`; button "Telegram'da
yuborish" opens the group link and the folder, so the player sends it themselves. No hidden upload.

## Bug report template (pinned)
```
Versiya: v0.x.y
Nima bo'ldi:
Qanday qaytarish mumkin (1, 2, 3):
Kutgan natija:
Skrinshot/video:
Kompyuter: protsessor, RAM, videokarta
```

## Patch notes
After each update (via the in-game updater), one post: version, 3-6 bullets in plain Uzbek ("Endi
mashina tezroq to'xtaydi"), one screenshot, thanks to testers by name if they agree. Use the
`patch-notes` skill for the draft. Same text shown in the game's "Yangiliklar" screen.

## Turning feedback into work
Weekly: tag each report (bug/idea/balance), count duplicates, top 5 go to the roadmap with the
master numbering (plan doc "Umumiy ro'yxat"). Reply to reporters when fixed.

## Moderation
Rules pinned: no insults, no politics/religion fights, no piracy links, no selling accounts. Two
moderators minimum; slow mode on announcements comments.

## Sources
- Telegram Bot API docs; Telegram channel/group admin features
- Common indie community practice (closed tester group, public announcements)
