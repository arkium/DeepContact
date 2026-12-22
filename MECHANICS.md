# Deep Contact — mechanics sheet

Deep Contact is a clean-room game inspired by *688 Attack Sub* (Electronic Arts, 1989). No code,
data, graphics, sounds or text from the original game were used, disassembled or copied, and the
original's numbers were never looked up. **Every value below is estimated** from how this kind of
submarine game plays and from public real-world figures (688-class and Alfa-class submarines,
Mk48 torpedo, Harpoon missile). The values live in `scripts/core/sim_types.gd` (constants and
`vessel_spec`) and in `data/missions.json`.

## Player submarine (688 class)

| Value | Number | Source |
| --- | --- | --- |
| Max speed | 33 kt | estimated (public 688 figure) |
| Acceleration | 0.6 kt/s | estimated |
| Turn rate | 0.15 °/s per knot, min 0.3, max 3 °/s | estimated |
| Depth change rate | 3 ft/s + 0.1 ft/s per knot | estimated |
| Max ordered depth | 1400 ft | estimated |
| Test depth (hull damage below) | 1300 ft, 1 %/s + 1 % per 50 ft below | estimated |
| Crush depth (instant loss) | 1450 ft | estimated |
| Seabed | 1800 ft | estimated |
| Periscope depth | 60 ft (usable to 65 ft) | estimated |
| Hull | 100 % | estimated |
| Start | 150 ft, 5 kt, heading 000 | estimated |

## Player submarine (Soviet K-123, Alfa class)

| Value | Number | Source |
| --- | --- | --- |
| Max speed | 42 kt | estimated (public Alfa figure) |
| Acceleration | 0.9 kt/s | estimated |
| Own noise | 100 dB + 1.1 dB/kt (louder than the 688) | estimated |
| Max ordered depth | 2100 ft | estimated |
| Test depth / crush depth | 2000 ft / 2200 ft | estimated |
| Loadout | 8 noisemakers | estimated |

## Noise and sonar

| Value | Number | Source |
| --- | --- | --- |
| Own noise | 95 dB + 0.8 dB/kt | estimated |
| Cavitation | above 8 kt + depth/60 ft, +12 dB | estimated |
| Periscope wake | +3 dB when scope up above 5 kt | estimated |
| Transmission loss | 20·log10(range nm) + 70 dB | estimated |
| Thermal layer | 350 ft, 12 dB loss across it | estimated |
| Player detection threshold | 25 dB, +0.8 dB per knot above 10 kt (flow noise) | estimated |
| Baffles (deaf arc astern) | ±30° around the stern | estimated |
| Classification time | 30 s of tracking | estimated |
| Firing solution (TMA) time | 90 s of tracking | estimated |
| Contact lost after | 180 s unheard | estimated |
| Active ping range | 15 nm (6 nm across the layer) | estimated |
| Ping counter-detection | all hunters within 25 nm learn our position | estimated |
| Ping cooldown | 10 s | estimated |
| Waterfall | 1 line per sim second, 150 lines kept | estimated |
| Periscope sighting | surface ships within 6 nm (12 nm at 6x zoom), 40° / 10° field of view | estimated |

## Weapons

| Value | Number | Source |
| --- | --- | --- |
| Torpedo tubes | 4 | estimated (public 688 figure) |
| Loadout | 3 Mk48 + 1 Harpoon loaded; 14 Mk48, 4 Harpoon spare; 10 noisemakers | estimated |
| Reload time | 30 s | estimated |
| Mk48 speed / range | 55 kt / 20 nm | estimated (public figure) |
| Mk48 seeker | enables after 0.8 nm, 2 nm range, ±40° cone, 25 °/s turn | estimated |
| Mk48 wire | guided to the target while the wire holds; parts above 20 kt own speed or after 12 nm | estimated |
| Mk48 damage | 100 (sinks any ship) | estimated |
| Harpoon speed / range | 500 kt / 60 nm, surface targets only | estimated |
| Harpoon seeker | 6 nm, ±30° | estimated |
| Harpoon damage | 70; a frigate shoots it down 35 % of the time | estimated |
| Hit distance | 0.08 nm torpedo, 0.15 nm missile | estimated |
| Noisemaker | lasts 90 s; torpedoes treat it as closer (×0.6) than a real target | estimated |
| Launch transient | hunters within 8 nm get a rough fix (±1 nm) | estimated |

## Enemies

| Ship | Max speed | Noise | Detects us at | Weapons | Score |
| --- | --- | --- | --- | --- | --- |
| Merchant | 16 kt | 114 dB + 0.6/kt | — | — | 500 |
| Frigate | 30 kt | 104 dB + 0.8/kt | passive 27 dB, active ping every 20 s to 7 nm (3.5 across layer), sees a raised scope within 4 nm | 6 torpedoes, 1 per 120 s, fires inside 6 nm | 750 |
| Alfa submarine | 42 kt | 100 dB + 1.2/kt | passive 22 dB | 8 torpedoes, 1 per 90 s, fires inside 7 nm; 4 noisemakers | 1500 |
| Neutral ship | 14 kt | 112 dB + 0.5/kt | — | — | −1500 (penalty: identify before firing) |
| Kilo submarine (diesel) | 20 kt | 88 dB + 0.9/kt | passive 23 dB | 6 torpedoes; 4 noisemakers | 1200 |
| Akula submarine | 33 kt | 93 dB + 0.85/kt | passive 21 dB | 10 torpedoes; 6 noisemakers; hull 110 | 1800 |
| Typhoon SSBN | 25 kt | 98 dB + 0.9/kt | passive 24 dB | 4 torpedoes; 8 noisemakers; double hull (200) | 2500 |
| ASW helicopter | 110 kt | 116 dB + 0.15/kt | dipping sonar 24 dB, sonobuoys (4 nm, 240 s) | 2 torpedoes | 0 |

Enemy torpedo: 45 kt, 10 nm, seeker 1.5 nm ±35° after 0.5 nm, 20 °/s turn, damage 55–85.
All values estimated.

Behaviour (estimated):

- Merchants steam on their course; once alerted they speed up to 16 kt and zig-zag ±45° every 45 s.
- Frigates escort the convoy (station 2 nm ahead) or patrol waypoints; when they learn where we are
  they sprint to the spot at 24 kt pinging, then hunt at 15 kt and fire; they circle and search
  when they lose us and give up after 10 minutes.

- The Alfa patrols at 10 kt, 500 ft; when it learns where we are it closes at 28 kt to 5 nm, slows
  to 8 kt and fires; near the last known spot it slows to 6 kt and circles to listen.

- Any ship with one of our torpedoes within 3 nm evades at full speed; the Alfa also drops a
  noisemaker and changes side of the layer.

- An explosion alerts every ship within 15 nm and gives hunters a rough fix (±1.5 nm).

## Masts and sensors (periscope depth)

| Value | Number | Source |
| --- | --- | --- |
| ESM mast | detects enemy radar emissions within 28 nm | estimated |
| Surface radar | 18 nm sweep; enemies within 30 nm can detect it | estimated |
| Stadimeter | manual range from the known mast height (frigate 105 ft, merchant 85 ft, neutral 75 ft) | estimated |
| Environment | day/night, haze and sea state reduce optical range and raise ambient noise | estimated |
| Bathymetry | shoals, islands and coasts: grounding, line-of-sight masking, active-sonar echoes | estimated |

## Time and missions

| Value | Number | Source |
| --- | --- | --- |
| Time compression | x1, x2, x4, x8, x16, x32 | estimated |
| Auto drop to x1 | new contact, torpedo warning (5 nm), damage | estimated |
| Torpedo warning range | 5 nm | estimated |

1. Target Practice — sink 2 slow merchant hulks (no threats). North Atlantic training range.
2. Convoy Raid — 3 merchants at 12 kt + 1 escort frigate; sink 2 merchants. Norwegian Sea.
3. Hunter-Killer — 1 Alfa submarine + 1 frigate; sink the Alfa. Barents Sea.
4. Strait Ambush — GIUK gap at dusk: shallow strait, neutral coasters to identify before firing.
5. Typhoon Hunt — Barents Sea at night: a Typhoon SSBN screened by an ASW helicopter.
6. Alfa Breakout — Skagerrak approaches at dawn: archipelago and haze; recommended boat: the Alfa.

The full mission data (texts, units, waypoints, objectives, terrain) is in `data/missions.json`.
The dynamic campaign chains the missions and keeps damage, loadout and rank in
`user://campaign.json`.

## Controls

F1–F6 / Tab stations (Conn, Sonar, Nav, Weapons, Scope, Radio) · Left/Right heading ±5° (hold to
turn the order) · Up/Down speed ±1 kt · PgUp/PgDn or W/S depth ±50 ft · 0 stop, 9 flank ·
+/− time compression · T / Shift+T target · Space ping · 1–4 tube · M/N weapon to load · L load ·
F/Enter fire · D noisemaker · P periscope · Q/E or drag turn the scope · Z zoom (scope, or chart on
the Nav station) · X ESM mast · R radar · G stadimeter · V read the orders aloud · mouse wheel chart
zoom · H help · F7 voice · F8 sound · F9 CRT filter · F10 or the FR | EN button: language (French by
default, choice remembered) · Esc pause (Q while paused: abandon the mission).
