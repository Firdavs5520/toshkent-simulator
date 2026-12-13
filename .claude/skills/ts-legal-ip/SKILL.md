---
name: ts-legal-ip
description: Keep Toshkent Simulator legally clean before any release - real car brands and logos (Chevrolet, UzAuto), real places and buildings, real company names, OpenStreetMap ODbL attribution and share-alike for map data, CC BY / CC0 asset credits, fonts and music licences, AI-generated content, the game's own name and trademark search. Not legal advice. Use before adding any real-world brand, place, logo, asset or music, and before store submission.
---

# Legal and IP checklist (not legal advice)

## Real-world things
| Thing | Rule for this game |
|---|---|
| Car brands, models, logos (Chevrolet Cobalt, Nexia, Matiz, Damas, Malibu) | No brand names, no logos, no badges. Lookalike shapes with own names (Kobra, Neksus, Uchqun, Damoq, Matis). Avoid copying exact grille/badge designs. The current logo has Chevrolet/Malibu marks: remove before store release (owner agreed). |
| Real places (Chorsu, TV tower, Amir Temur square, metro stations) | Generally fine to depict public places and street names. Do not imply official endorsement. |
| Real company names and logos (banks, mobile operators, shops, brands on signs) | Do not use. Make parody-free original names (not mocking a real brand). |
| Police/government symbols | Generic "politsiya" livery, no real coat of arms, no real uniforms' insignia. |
| Real people | No real politicians, celebrities or bloggers by name or likeness without written permission. |
| "GTA" | Never in the game name, store text, art or marketing (trademark). "Inspired by open-world games" is fine. |

## Map data (OpenStreetMap, ODbL 1.0)
- Credit "© OpenStreetMap contributors" visibly (credits screen and the map/minimap screen) with a
  link to openstreetmap.org/copyright. Already in CREDITS.txt; also show in-game.
- The game is a "Produced Work": the game itself is not ODbL. But if you distribute the **derived
  database** (e.g. `assets/city/tashkent.city` as a data file others can extract), it may be a
  "Derivative Database" under share-alike: be ready to offer that database (or the build script and
  OSM extract date) under ODbL on request. Simplest: document the pipeline (`tools/osm/build_city.py`)
  and offer the derived data openly.
- No satellite imagery (copyright), already the project rule.

## Assets
- Only CC0 / CC BY (and MIT/Apache for code). CC BY: author, title, licence, link in CREDITS
  (in-game credits screen too). No NC (non-commercial) or ND assets in a game you may sell.
- Mixamo animations/characters: Adobe's terms allow use in games; you cannot redistribute them as
  standalone files. Keep them inside the game pack.
- Fonts: check OFL/Apache; OFL fonts can be embedded, keep the licence file.
- Music: only own, commissioned with a written licence, CC0/CC BY, or AI music whose terms grant
  commercial use (check each service's terms; some require a paid plan). No real songs on the
  radio without licences.
- AI-generated images/voices/models: check the tool's commercial terms; do not generate likenesses
  of real people or brand logos.

## Game name and brand
Before stores: search "Toshkent Simulator" in WIPO Global Brand Database, Steam and stores; consider
registering the mark in Uzbekistan (Intellectual Property Agency) later.

## Release gate
- [ ] No brand logos or names in models, textures, UI, store art
- [ ] CREDITS complete (OSM, every CC BY asset, fonts, music, tools)
- [ ] OSM attribution visible in game
- [ ] Every asset has a licence row in assets CREDITS.md
- [ ] Store texts do not mention other games' trademarks

## Sources
- ODbL 1.0 and OSM Attribution Guidelines (osmfoundation.org)
- Creative Commons licence deeds (CC0, CC BY 4.0)
- Adobe Mixamo FAQ / terms; SIL Open Font License
- WIPO Global Brand Database
