---
name: ts-combat-feel
description: Make fist fights, melee and (optional) firearms feel good in a third-person open-world game in Godot 4.7 - hit windows, hitboxes and hurtboxes, hit-stop, reactions, knockdowns into ragdoll, aim assist, recoil and readable damage, with a light tone and age rating in mind. Use when fights feel floaty, hits do not register or shooting feels like a toy.
---

# Combat feel (melee first, guns optional)

Tone note: Toshkent Simulator is a light, life-sim style city game. Prefer fist fights, hooligans
(item 212) and police scuffles. Firearms raise the age rating (see `ts-age-rating-store`); keep
them optional and rare if used at all.

## Melee structure
- Every attack has **startup / active / recovery** frames. Jab: 6/3/10 frames at 60 FPS. Heavy:
  14/4/20. Show it with animation events (`AnimationPlayer` method tracks) that enable a hitbox
  `Area3D` only during active frames.
- Hitbox (attacker's fist/foot `Area3D`) vs hurtbox (victim's body `Area3D`s on separate collision
  layers). One hit per target per swing (keep a set of already-hit targets).
- Input buffer 0.15 s, so pressing a little early still chains combos.
- Soft lock-on: when attacking, rotate up to 30 deg toward the nearest enemy in a 90 deg cone within
  3 m (this is "magnetism"; it hides animation spacing issues).

## Impact
On a hit, in this order, same frame:
1. Hit-stop: freeze attacker and victim animation for 50-90 ms (`AnimationTree` speed 0, or
   `Engine.time_scale` only for very big hits).
2. Victim reaction by direction and strength: flinch (light), stagger (heavy), knockdown into
   ragdoll with impulse at the hit point (very heavy or last hit).
3. Camera trauma +0.2..0.4; controller rumble `Input.start_joy_vibration(0, 0.3, 0.6, 0.12)`.
4. Sound: whoosh on swing start, impact layered (body thud + cloth + voice grunt), random pitch
   0.95-1.05, never the same sample twice in a row.
5. Small particles (dust) and a 1-frame white flash on the victim's material.

## Enemy behaviour in a group
Use an **attack token** ring: only 1-2 enemies may attack at a time; the others circle at 3-4 m and
taunt. Without this, groups stun-lock the player. (See the existing `attack-token-queue` skill.)

## Guns (if added)
- Hitscan with a short tracer; recoil = camera kick (pitch +1..3 deg, recovering in 0.2 s) + spread
  growth; first shot accurate.
- Aim assist on gamepad: slow-down near targets (sensitivity x0.5 inside a cone) and light
  pull; none on mouse.
- Damage numbers off by default; use hit markers and enemy reaction instead.
- Hit zones: head x2, body x1, limbs x0.7.

## Health and fairness
Player regenerates slowly out of combat; health bar ring on the minimap (UI spec). Show where damage
comes from (screen-edge marker). Knockouts send the player to hospital with a fee, never permadeath.

## Checklist
- [ ] Every hit has animation + sound + camera + rumble feedback within the same frame
- [ ] A 3-enemy fight is winnable for a new player
- [ ] Hitboxes debug-drawable in F3 overlay

## Sources
- Masahiro Sakurai on hit-stop and frame data (YouTube "Creating Games" series)
- "Juice it or lose it" (Jonasson & Purho, 2012); Vlambeer "The Art of Screenshake" (Jan Willem Nijman, 2013)
- Freeflow combat and attack-token designs as used in brawler games (see the attack-token-queue skill)
- Godot docs: Area3D, AnimationPlayer method tracks, Input.start_joy_vibration
