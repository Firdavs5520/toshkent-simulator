---
name: ts-uzbek-writing
description: Write natural, funny, respectful Uzbek game text for Toshkent Simulator - dialogue, NPC barks, phone messages, radio, mission briefings, UI strings, Tashkent street speech, Russian code-switching, humour types that land, taboos to avoid, Latin script rules and string length. Use whenever writing or reviewing any player-facing Uzbek or Russian line in the game.
---

# Uzbek game writing (Tashkent voice)

The owner writes and plays in Uzbek; Russian is the second UI language (`scripts/lang.gd`). Text must
sound like real people in Tashkent today, not like a translated textbook.

## Script and spelling
- **Latin** Uzbek (official): o', g', sh, ch, ng. Use the real apostrophe forms consistently in code
  strings (project convention: plain `'` as in `o'yin`); never mix with Cyrillic in one string.
- Numbers and money: `150 000 so'm` (space thousands), time `18:30`, dates `13-dekabr`.
- Keep UI strings short; Uzbek is ~20-30 % longer than English. Test buttons at 1280x720.

## Registers (pick one per character)
| Who | Register | Example |
|---|---|---|
| Elders, officials, police | polite "Siz", -siz, -ingiz endings | "Hujjatlaringizni ko'rsating, iltimos." |
| Friends, peers | "sen", short, slang | "Qayerdasan, aka? Tez kel!" |
| Bazaar sellers | warm, selling, haggling | "Keling, keling, aka, arzon beraman!" |
| Taxi drivers | chatty, opinions, Russian mixed | "Probka-da, uka, Chilonzordan aylanib o'tamiz." |
| Kids | playful, simple | "Amaki, to'pni otib bering!" |
Address words carry warmth: aka, uka, opa, singlim, amaki, xola, bratan (street), domla (teacher),
hoji (elder who did Hajj, respectful).

## Code-switching
Tashkent speech mixes Russian words naturally: `probka`, `marshrutka`, `normalno`, `davay`, `kstati`,
`remont`, `zachem`. Use it for city characters in moderation (1 word per line, not whole Russian
sentences unless the character is Russian-speaking).

## Humour that works
- Everyday absurdity: traffic, Damas drivers, bazaar haggling, neighbours who know everything,
  weddings (to'y) that last forever, mother calling at the wrong moment, plov debates.
- Self-irony and warm teasing, never mean.
- Callbacks: a character remembers the player's last mistake.
- Short barks beat long jokes (2-6 words for barks, < 90 characters for subtitles).

## Taboos (do not write)
- Jokes about religion, prayer, Islam, other faiths; ethnic stereotypes; regional mockery
  (Andijon vs Toshkent jokes can hurt; avoid).
- Real politicians, real businesses' names as jokes, real police corruption (no bribery, roadmap 84).
- Sexual content, crude insults; mild words only ("ahmoq", "qovoqbosh" at most).
- Glorifying drunk driving or drugs.

## Line rules
- One idea per line. Subtitles max 2 lines x 42 characters.
- Write barks in sets of 4-6 variants so they do not repeat; tag with context:
  `[ped_bumped] "Ehtiyot bo'ling!" / "Ko'zing qayerda?" / "Voy, oyog'im!"`.
- Missions: brief in 2-3 lines; the goal is always clear in the last line ("Bozorga borib, 3 kg sabzi
  ol.").
- Every string goes through `lang.gd` keys, Russian version written by intent, not word for word.

## Review checklist
- [ ] Would a 25-year-old from Chilonzor say this out loud?
- [ ] Register matches the speaker and listener
- [ ] No taboo topic, no real person
- [ ] Fits in its UI box at the minimum resolution
- [ ] Russian version reads naturally

## Sources
- Uzbek Latin alphabet (1995 reform, 2019 updates)
- Project memory and owner feedback (Uzbek-speaking owner from Tashkent)
- Game localization practice (see `game-localization` and `vl-godot-i18n` skills)
