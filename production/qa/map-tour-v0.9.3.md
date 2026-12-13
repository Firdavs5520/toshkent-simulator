# Map tour v0.9.3 — defect list

Tour: `godot --path . -- --maptour` (tools/osm/map_tour.gd). 35 points (spawn, Amir Temur, landmarks,
places, 5x5 grid over the map) x 4 views (car / eye / side / air). Shots in /tmp/tour, contact sheets reviewed.

| # | Severity | Defect | Where | Fix |
|---|---|---|---|---|
| 1 | Critical | Trees standing in driving lanes (dual carriageways: left-side street trees of one carriageway landed on the other) | 21, 22, 24, 32, 33 | every tree tested against all nearby carriageways + sidewalks (median trees kept) |
| 2 | Critical | Railway station building + square sitting across Turkiston street | 08 | `main.free_spot()`: station/stadium/park move to the nearest spot whose footprint touches no road |
| 3 | High | Buildings overlapping carriageways / duplicate overlapping buildings | 26 | pipeline `clean_buildings()`: drop buildings >25% on carriageway, drop >60% overlaps, drop OSM trees on roads |
| 4 | High | Bare beige "sand" ground everywhere; city reads as desert | most air shots | ground and yard colours moved to dry grass / earth |
| 5 | Medium | Hip roofs drawn over the bounding box of L-shaped houses: leaning roof planes outside walls | 33, 21 | hip roof only when footprint/OBB > 0.86, flat roof otherwise |
| 6 | Medium | Toy-like saturated roof colours (bright blue/teal) | air shots | muted galvanised / faded green / maroon palette |
| 7 | Medium | Tree trunks too thick (0.38 m radius cone), read as black poles | eye shots | trunk 0.13-0.24 m, warmer brown |
| 8 | Medium | Lamp posts of the left side of one-way carriageways landing in the other carriageway | 32 | lamp spot skipped when it falls on another carriageway |
| 9 | Low | 2 building model surfaces failed to load (custom arrays) | log | custom arrays dropped, empty surfaces skipped |
