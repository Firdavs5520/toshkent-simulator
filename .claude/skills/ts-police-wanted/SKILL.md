---
name: ts-police-wanted
description: Design a fair wanted-level and police pursuit system for an offline open-world city game - crimes and witnesses, heat levels 0-5, search zones, line-of-sight, pursuit driving, roadblocks, losing the police, arrest and fines, no-bribery rule. Use when police feel unfair, teleport, never stop chasing or are too easy.
---

# Police, wanted level and pursuits

Project context: `scripts/police.gd` already has `wanted` 0-5, `violation(kind, level, fine, seen)`,
pursuers spawned up to `min(wanted, 4)`, `main.arrest(wanted)`. Roadmap item 84: **no bribery
mechanic**. Keep police "militsiya/politsiya" generic, no real logos.

## Crime to heat
| Crime | Heat | Needs witness? |
|---|---|---|
| Speeding > 30 km/h over, red light | fine only (camera or patrol) | camera or patrol in sight |
| Hitting a parked car | 0 (or fine) | yes |
| Hitting a pedestrian | 1-2 | yes |
| Fight / hooligan | 1 | yes |
| Stealing a car | 2 | yes (owner or police) |
| Attacking police | 3 | always |
| Repeated / deadly | 4-5 | always |

A **witness** is any NPC or police within 25 m with line of sight (one raycast, done once at the
moment of the crime). Civilians "report" after 3-8 s (they take out a phone): this gives the player a
window to flee before the stars appear. Police seeing it = instant.

## Levels
- 1: one patrol checks the area, fine if caught. 2: two cars, they chase. 3: more cars, they ram
  lightly, roadblocks on main roads. 4: aggressive ramming, spike strips. 5: everything; still no
  helicopters with guns if the tone of the game is light.
- Max chasers on screen: 2/3/4/5/6 for levels 1-5 (PC), fewer on phones.

## Search and losing them
- The heat has a **last known position** (LKP). While any police sees the player, LKP updates and a
  timer stays full.
- When nobody sees the player, show the search circle on the minimap (radius 80 m + 40 m per level,
  centred on LKP, drifting slowly). Police drive to random points inside it.
- Leave the circle and stay unseen for 10 s + 5 s per level: heat drops by one; keep dropping.
- Hiding spots: garages, car wash, changing clothes or car lowers detection.
- Never spawn police in view, never closer than 60 m, never in front of the player in a dead end.

## Pursuit driving
- Pursuers use the same traffic lane graph to path to the player, then switch to direct steering
  inside 40 m: aim at a point ahead of the player (`target = player_pos + player_vel * t_lead`,
  t_lead 0.6-1.0 s). This is what makes them cut corners and box in.
- Rubber band only a little: police max speed = player speed x 0.95..1.05 by level. Do not let them
  teleport.
- PIT manoeuvre at level 3+: come alongside the rear quarter, steer in.
- Traffic reacts: civilians pull over for sirens.

## Arrest
- Arrest when the player is stopped (< 2 km/h) with a police within 4 m for 3 s, or on foot with
  hands up. Show a 3 s "Taslim bo'lish" ring, so it is never instant.
- Result scales by level: fine, licence points, car impounded (impound lot from `IMPOUND`), short
  prison scene at 4-5. Never delete the save or the player's cars permanently.
- No bribery option (roadmap 84). The phone "lawyer" can reduce a fine later as a paid service.

## Feedback
Stars on the HUD flash when changing; police radio lines ("Oq Kobra, Bunyodkor ko'chasi tomon") make
it feel alive; siren audio by distance; minimap shows police cars as blinking dots only in view range.

## Tuning numbers to expose (data file)
witness_radius, report_delay_min/max, search_radius_base/per_level, cooldown_base/per_level,
max_chasers[5], police_speed_factor[5], spawn_min_dist, arrest_time.

## Checklist
- [ ] A crime without a witness never gives stars
- [ ] Level 1-2 can be escaped by normal driving in under 60 s
- [ ] Police never appear on screen out of nowhere
- [ ] Arrest is never instant and never loses progress

## Sources
- Game design references on heat systems in open-world crime games (wanted stars, search circles); none copied
- Craig Reynolds, "Steering Behaviors for Autonomous Characters" (1999): pursuit with lead time
- Godot docs: NavigationAgent3D, PhysicsDirectSpaceState3D.intersect_ray
