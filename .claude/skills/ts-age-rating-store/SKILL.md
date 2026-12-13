---
name: ts-age-rating-store
description: Plan age ratings and store policy compliance for the game - IARC questionnaire (Google Play, Microsoft), ESRB/PEGI expectations, Apple age rating, Steam content survey, how violence, crime, alcohol, gambling, 18+ venues and user-generated content change the rating, loot box and simulated gambling rules, and region notes. Use before adding content that could raise the rating and before store submission.
---

# Age rating and store policies

Owner's rules: stores only after full polish; item 218 = no gambling; item 84 = no bribery; 18+
places were requested earlier, so decide early how far that goes.

## What moves the rating (typical outcomes, verify with the real questionnaire)
| Content | Likely effect |
|---|---|
| Cartoon/light fist fights, no blood | PEGI 7-12 / ESRB E10+-T |
| Realistic violence against humans, guns | PEGI 16 / ESRB M (blood and gore push to 18) |
| Crime as gameplay (stealing cars, police chases) | Usually 12-16 depending on realism |
| Alcohol/tobacco shown | Can add descriptors; glamorising -> higher |
| Nudity / sexual content, strip clubs | PEGI 18 / ESRB M or AO; Apple 17+ and may be rejected; Play has strict rules |
| Simulated gambling (casino) | PEGI 18 in Europe for gambling depiction/teaching; many stores restrict. Project rule: none |
| Paid random items (loot boxes) | Disclosure required on Play/App Store; banned/restricted in some countries. Avoid |
| Online chat / UGC | Interactive elements label; moderation duties (offline for now) |

Recommendation for this game: aim for **PEGI 12 / ESRB T** - fist fights, cartoonish crime,
no blood, no nudity, "18+ places" shown only as closed venues or skipped. This keeps Play, App Store
and Steam simple and the family audience in Uzbekistan.

## Stores
- Google Play: IARC questionnaire in Play Console; Families policy if kids are a target (avoid unless
  intended); data safety form (see `ts-crash-privacy`).
- Apple: age rating questionnaire (new 13+/16+/18+ tiers since 2025); guideline 1.1 objectionable
  content; no real-money gambling without licences.
- Steam: content survey (violence, nudity, mature topics); "Adult Only" hides the game for many
  users.
- Microsoft Store: IARC.
- Answer honestly; a wrong rating can get the game removed later.

## Region notes
Uzbekistan: no store-level rating system of its own on Play/Steam, but local law and culture make
nudity, alcohol promotion and religious mockery risky. Russia (second language): 18+ and
"propaganda" laws are strict; keep content neutral.

## Gate
- [ ] Content list per release with rating impact
- [ ] Questionnaire answers saved in production/release/
- [ ] Store screenshots and trailer match the rating

## Sources
- IARC (globalratings.com), PEGI and ESRB category descriptions
- Google Play Developer Policy Center (Inappropriate content, Gambling, Data safety)
- Apple App Store Review Guidelines (1.1, 5.3), Steamworks content survey docs
