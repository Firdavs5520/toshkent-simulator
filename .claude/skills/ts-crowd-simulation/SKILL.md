---
name: ts-crowd-simulation
description: Fill a Godot 4.7 open-world city with many pedestrians without stutter - sidewalk graph, crossings, daily schedules, small talk groups, reactions to cars, crimes and rain, avoidance, animation LOD, MultiMesh far crowds and pooling. Use when on-foot crowds stutter, NPCs walk into walls or roads, or the city feels empty.
---

# Crowds and pedestrians

Project context: `scripts/pedestrians.gd` and `scripts/osm_peds.gd` (pairs that stop and talk,
`_find_pairs`). Known problem: on-foot crowd stutter. Characters: 46 Mixamo skinned bodies.

## Budget first
| Distance | What runs | Max count (PC / phone) |
|---|---|---|
| < 25 m | full skeleton, AnimationTree, look-at, reactions | 20 / 8 |
| 25-70 m | skeleton with `AnimationPlayer` at 15 Hz, no IK | 40 / 15 |
| 70-150 m | impostor or `MultiMeshInstance3D` (vertex-animated or static poses) | 150 / 40 |
| > 150 m | nothing | - |

Stutter usually comes from: instancing scenes at runtime (do pooling, instance at load), many
`AnimationTree` updates, per-NPC `NavigationAgent3D` path queries each frame, shader compile on first
sight of a new character material (warm up at loading screen), GC of dictionaries every frame.

## Movement
- Walk on a **sidewalk graph** made from OSM `footway`, `sidewalk` and an offset of each road
  (3-4 m from the road centre-line edge). Cross only at crossings (`highway=crossing`) and mid-block
  in mahalla streets.
- Each NPC follows graph edges with a lateral offset (-1..1 m) so they do not walk on one line.
- Avoidance: cheap separation from neighbours in a spatial hash (cell 4 m): push away if closer than
  0.6 m. Use NavigationServer RVO avoidance only for the 20 closest.
- Speed 1.2-1.5 m/s, elderly 0.9, kids 1.6 with stops.

## Life
- Schedules by hour: morning to metro/bus stops, noon to bazaar/shops, evening to parks, night few.
- Points of interest with "slots": bench (sit), bus stop (wait), chaikhana (sit, drink tea), shop door
  (enter, vanish, come back later), courtyard (kids play, elders talk).
- Groups of 2-4 walking together share one path and keep formation offsets.
- Variety: per-NPC random clothes colours (`set_look`), height 0.95-1.05 scale, walk speed, idle set.

## Reactions
- Car on sidewalk or fast car within 6 m: dodge sideways, then shout.
- Gunshot or fight within 30 m: flee away (panic), some film with phones, some call police (link to
  `ts-police-wanted` witnesses).
- Rain: open umbrella or run to cover; fewer spawns.
- Player bumps: stumble animation and a line ("Ehtiyot bo'ling!").

## Spawning
Spawn outside the frustum and 30-60 m away, despawn > 90 m and not visible; keep density by area
type (bazaar high, mahalla low, highway none). Pool size fixed.

## Debug
Overlay: graph, slots, NPC state labels; counters for each LOD tier; frame time of the crowd system.

## Checklist
- [ ] No hitch when walking into a busy bazaar (profile frame time spikes > 4 ms)
- [ ] Nobody walks into traffic except at crossings
- [ ] Crowd reacts to a crash within 0.5 s
- [ ] Density changes with time of day and weather

## Sources
- Craig Reynolds, "Steering Behaviors" (separation, path following)
- van den Berg et al., "Reciprocal Velocity Obstacles" (RVO, used by Godot avoidance)
- Crowd LOD practice from AAA open worlds (tiered animation update rates, impostors)
- Godot docs: MultiMeshInstance3D, NavigationServer3D avoidance, AnimationTree
