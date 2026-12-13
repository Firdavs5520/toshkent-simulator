---
name: ts-traffic-ai
description: Design and code believable city traffic for a Godot 4.7 open world on a real road graph (OpenStreetMap) - lanes, traffic lights, give-way, roundabouts, car following (IDM), lane changes, horn and road rage, buses at stops, emergency vehicles, spawning around the player and LOD. Use when traffic cars pile up, drive through each other, ignore lights or freeze the frame rate.
---

# City traffic AI

Project context: `scripts/road_graph.gd` (nav-compatible graph from OSM), `scripts/osm_traffic.gd`,
older `scripts/traffic.gd` (grid city). Cars are kinematic nodes moved along lanes, not physics bodies.
Keep it that way: physics only for the player car and for a car that just got hit.

## Data model
- **Lane graph**, not road graph: each OSM way becomes 1-N lanes per direction (`lanes`, `oneway`,
  `lanes:forward` tags; default 1 per direction, 2 on `primary`/`trunk`). Each lane = polyline +
  length + speed limit (`maxspeed` tag, default 60 urban, 40 residential, 20 `living_street`).
- **Junction** node: incoming lanes, outgoing lanes, a list of allowed **connections** (turn
  movements) and a **control**: `signal`, `priority` (main road vs side road), `roundabout`,
  `all_way`.
- Car state: `lane_id`, `s` (distance along lane), `v`, `route` (next 3-5 lanes only, re-plan
  lazily), `profile` (calm, normal, aggressive, taxi, bus).

## Car following: Intelligent Driver Model (IDM)
```
a = a_max * (1 - (v / v0)^4 - (s_star / gap)^2)
s_star = s0 + v*T + v*dv / (2*sqrt(a_max*b))
```
s0 = 2 m, T = 1.2-1.6 s (aggressive 0.9), a_max 1.5-2.5 m/s2, b = 2-3 m/s2, v0 = lane limit x
profile (0.9-1.15). `gap` = distance to the leader's rear, or to a stop line if red, or to the
player car if it is ahead in the lane (raycast or spatial hash). IDM never needs special "brake"
code: a red light is just a stopped leader at the stop line.

## Junctions
- Signals: one phase per approach group, green 20-35 s, amber 3 s, all-red 1.5 s. On amber a car
  stops if it can (`v^2 / (2*b) < dist_to_line`), otherwise it goes.
- Priority junctions: side-road cars stop at the line until the conflict zone is free for
  `t_gap` = 3 s of main-road arrivals.
- Conflict zones: precompute which connections cross; a car **reserves** its path through the box
  and only enters when nothing conflicting is reserved. This single rule removes almost all
  gridlocks. Never enter the box if the exit lane has no room ("don't block the box").
- Roundabouts (Tashkent has many): yield to cars already in the ring, ring lanes have priority.

## Lane changes (MOBIL, simplified)
Change if the advantage `a_new - a_now > 0.2 m/s2` and the new follower would not brake harder than
`b_safe` = 4 m/s2. Do it over 2-3 s along a smooth curve; turn the indicator on 1 s before.

## Local colour
- Taxis stop suddenly at the kerb, marshrutka/Damas stop at stops and at waving pedestrians.
- Horn: if the leader is stopped on green for > 2 s, honk (chance by profile). If the player
  blocks a lane for > 6 s, several horns.
- Some drivers run a late amber (aggressive profile 30 %). No car ever runs a clear red on purpose.
- Police, ambulance with sirens: cars within 60 m ahead pull right (`lane offset` +1.5 m) and slow.

## Spawning and LOD
- Spawn on lanes 120-300 m from the player, outside the camera frustum, never on screen.
- Despawn when > 350 m and not visible. Keep a fixed pool (40-80 cars on PC, 20-30 on phones).
- Update tiers: < 80 m every physics tick; 80-200 m every 3rd tick; > 200 m move along lane only, no
  junction logic except signals.
- Spatial hash (cell 20 m) for "who is ahead of me" queries. No per-car raycasts each frame.
- Render with `MultiMeshInstance3D` per car model for far cars; real nodes only near.

## When the player hits a traffic car
Switch that car to a `RigidBody3D` with the same mesh, apply the impulse, let it settle, then after
10 s off-screen return it to the pool. The driver may get out and shout (dialogue line), or call
police at wanted 1.

## Debug
F3 overlay: draw lanes, reservations (red boxes), each car's leader line and IDM accel. Log
"stuck > 20 s" cars with lane id; teleport-reset them if off-screen.

## Checklist
- [ ] 30 minutes of traffic with no permanent jam
- [ ] Cars stop for red, go on green, yield on side roads and roundabouts
- [ ] No car pops in on screen
- [ ] Frame time of traffic < 1.0 ms with 60 cars (profile with the Godot profiler)

## Sources
- Treiber, Hennecke, Helbing (2000), "Congested traffic states in empirical observations and microscopic simulations" (IDM)
- Kesting, Treiber, Helbing (2007), "General lane-changing model MOBIL"
- OpenStreetMap wiki: Key:lanes, Key:maxspeed, Tag:junction=roundabout
- Godot docs: NavigationServer3D, MultiMeshInstance3D
