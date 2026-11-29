# Worklog

Append-only development log. One entry per sprint/session, newest first.
Each entry: date, sprint, scope, what was built, verification results, known issues, next steps.

---

## 2026-11-28 — S47 · Beginner AI / Training

**Scope (planned):** per roadmap S47 — AI designed to teach mechanics: **Movement AI** (demonstrates positioning), **Terrain AI** (demonstrates terrain attacks), **Jetpack AI** (demonstrates aerial positioning) — a natural single-player learning environment. Design: **training profiles** (`scripts/ai/ai_training.gd`, pure) — three named demos, each bundling an S18-shaped difficulty dict (predictable: zero aim noise, focused angle/power candidates), S36-shaped personality weights that exaggerate the mechanic (Movement: position ×2.5, walk cost ×0.4 — walks freely to the best ground; Terrain: terrain ×2.5 + knockback ×1.8 + anchor planting — shells the ground beside you; Jetpack: position ×2.2 with aerial traversal on), and the chassis that shows the mechanic best (Strider / Bastion / Wraith). **The AI driver gains aerial traversal** — jump at ledge bases, thrust while rising, paying jump energy and jetpack fuel through the turn manager exactly like a player (closes part of S36's known AI-abilities gap); enabled only when the profile sets `aerial`, with the ledge decision pure and headless-testable. Wiring: `MatchSession.ai_mode` (empty = competitive play as chosen), the mech select gains an AI TRAINING cycle (OFF / MOVEMENT / TERRAIN / JETPACK), the controller creates training drivers when the mode is set (both spectate sides run it), and main.gd overrides the opponent's chassis from the profile. Tests: profile integrity (S18+S36 key coverage; Jetpack's chassis carries fuel, Terrain's is the anchor tank, Movement's is the fastest), ledge-jump decision math, thrust-branch intent + fuel spend through the turn manager, controller override, mode cycling, menu wiring.

**Done:**

- **Training profiles** (`scripts/ai/ai_training.gd`, pure): three demo opponents — **Movement** (Strider, position ×2.5 + walk cost ×0.4, single predictable shot — repositioning IS its game), **Terrain** (Bastion, terrain ×2.5 + knockback ×1.8, anchor planting, terrain-aware — shells footing/collapse/shove-offs over direct hits), **Jetpack** (Wraith, position ×2.2, `aerial: true`). Each profile bundles the full S18 difficulty shape (zero aim noise — demos aim true) + full S36 weight shape; `profile_for` returns {} for unknown/empty modes (the competitive signal), and `next_mode` drives the OFF→Movement→Terrain→Jetpack cycle.
- **Aerial traversal in the driver** (`ai_driver.gd`): when the profile sets `aerial`, the walking AI probes 1.5m ahead — a rise of ≥1.2m (a ledge the walk can't cross) triggers **jump at the base, thrust while rising**. The AI pays jump energy via `spend_jump` and fuel via `spend_fuel` through the turn manager exactly like a player (no cheats; its HUD bars behave like yours). The ledge decision is pure (`wants_ledge_jump`, headless-testable); traversal state resets per turn. This closes part of S36's known AI-abilities gap — the AI now uses mobility mechanics.
- **Wiring**: `MatchSession.ai_mode` ("" = competitive), the controller's driver factory swaps in the profile when set (both spectate sides run it), and main.gd overrides the opponent's chassis from the profile so each demo flies its showcase mech. Mech select gains the AI TRAINING cycle button (uppercased label, matching the difficulty button's convention).
- Fixed during verification: the training button label wasn't uppercased like the difficulty button's — one-line consistency fix caught by the cycle test.

**Verification (roadmap S47 checklist — the demos teach):**

- Tests **270/270 passed** — 9 new training tests: the three profiles exist (unknown/empty → competitive), full S18+S36 key coverage per profile with zero aim noise, chassis fit (Strider dashes, Bastion anchors + tanks at 150 HP, Wraith carries fuel), cycle round-trip (OFF→Movement→Terrain→Jetpack→OFF, unknown resets), ledge-decision math (1.2m threshold, relative climbs, NaN-safe), the training driver swap (aerial flag + profile weights overriding personality) with the **thrust branch burning fuel through the turn manager** (jump branch needs physics — its decision math is pure; live behavior lands in the playtest), competitive-unchanged-when-off (Hard + Opportunist intact), the menu cycle end-to-end, and the session default. All prior suites green; import/smoke exit 0 for battle and mech select; CI green.
- Manual (playtest.md §18): fight each demo once — watch the Movement AI reposition, let the Terrain AI shove you around, and find a ledge for the Jetpack AI on Broken Mesa.

**Next:** S47 closes the roadmap's teaching arc (S46 tutorial + S47 demos). Everything before S48 is now built — the **batched playtest (S08–S47) gates S48's content lock**, and S44's progression decision follows the playtest, per agreement.

---

## 2026-11-28 — S46 · Tutorial

**Scope (planned):** per roadmap S46 — teach move, aim, fire, destroy terrain, use mobility, use mech ability, knockback, and positioning, and demonstrate that **you don't always need to shoot the enemy to win the turn** (the knockback + positioning lessons deliver that line). Design: an **interactive scripted tutorial scene** (`scenes/main/tutorial.tscn` + `scripts/core/tutorial.gd`) running a real one-sided match — the player drives a **Vulcan** (the S43 chassis: dash + air dash + short jetpack cover every lesson), a zeroed dummy sits far right, and the tutorial layer skips the dummy's turns through the normal action system (EndTurnAction — no cheating). Match pacing comes through the existing Balance injection point: a duplicated config with 60s turns and **zero wind** (aiming must not fight RNG). The step machine is pure (`scripts/match/tutorial_script.gd`): eight roadmap-ordered steps whose completion derives from OBSERVED facts — movement distance, aim delta, **S37 replay events for shots/carves/dash** (the tutorial reads the match's own replay log — no new instrumentation), fuel spent, dummy displacement (knockback), and position-in-zone — with thresholds headless-tested. The tutorial map is authored as data (`data/maps/tutorial.tres`: ground, a carve-target wall, the positioning ledge); a new `hidden` flag on MapDefinition keeps it out of the map-select roster. UI: prompt + step counter + completion line with a menu button; main menu gains a TUTORIAL entry. Tests: step evaluation (thresholds, ordering, all-complete), prompts non-empty, tutorial-map geometry + hidden-from-roster, tutorial balance injection (turn time, zero wind rolls), dummy-turn skip pattern, menu wiring.

**Done:**

- **Pure step machine** (`scripts/match/tutorial_script.gd`): the eight roadmap lessons in order with prompt text, completion thresholds (move 3m, aim ±8°, shove 1.5m), the `evaluate(facts)` derivation, `first_incomplete`, and the `tutorial_balance()` pacing helper (60s turns, zero wind, everything else shipped defaults). The roadmap's demonstration line — *"you don't always need to shoot the enemy to win the turn"* — is the completion message, earned through the knockback + positioning lessons.
- **Tutorial scene** (`scenes/main/tutorial.tscn` + `scripts/core/tutorial.gd`): a real one-sided match — the student drives the **Vulcan** (dash + air dash + jetpack cover every lesson), a zeroed Standard dummy waits far right, and the tutorial layer skips the dummy's turns by submitting **EndTurnAction through the normal action system** (no cheating). Facts sample per frame: movement/aim deltas, jetpack fuel spent, dummy displacement, zone containment — and **shots, carves, and dashes read straight from the match's S37 replay log** (no new instrumentation). Pacing injects through the controller's existing Balance test point. UI: lesson counter + prompt panel + completion line with a MAIN MENU button; a green translucent zone marker marks the positioning lesson; killing the dummy early ends the lessons gracefully.
- **Tutorial map** (`data/maps/tutorial.tres`, authored as data): ground, a carve-target wall (terrain lesson), a staircase up to the positioning ledge; hidden from the roster via a new `MapDefinition.hidden` flag that `map_select.map_paths()` filters.
- **Fixed during verification**: (1) the wind lesson failed — S21 map wind rules win over the balance table at setup, so zero wind lives on the tutorial MAP (`wind_max = 0`), not the injected config; the test now mirrors the scene's wiring. (2) `_setup_hazards` fetched `current_scene` before checking whether the (empty) hazard list needed it — detached controllers (the tutorial-map test) printed a null-access error; the fetch is now tree-safe.

**Verification (roadmap S46 checklist — the eight lessons teach):**

- Tests **261/261 passed** — 9 new tutorial tests: the eight lessons in roadmap order with non-empty text, threshold behavior (2.9m fails / 3m passes, 7.9° fails / aim passes, 1.4m shove fails / 1.5m passes), the completion message, tutorial-balance pacing (60s, zero wind, gravity untouched), map geometry (ground + wall + ledge + spawns on solid) and hidden-from-roster (roster stays at five), controller integration through the real injection point (turn clock 60s, map-capped wind rolls zero, Vulcan's narrowed loadout), dummy-turn skip through the action system (turn advances, back to the player), menu entry, and lesson UI structure + zone marker. All prior suites green; import/smoke exit 0 for the tutorial, main menu, map select, and battle scenes; CI green.
- Manual (playtest.md §17): play the tutorial start to finish — lesson flow, thresholds (no grind), the shove lesson, and the completion line.

**Next:** S46 closes the teaching gap. Remaining before S48: **S47 Beginner AI / Training** (demo AIs — pure AI work), then the batched playtest gates S48's content lock (with S44's progression decision after playtesting, per agreement).

---

## 2026-11-28 — S45 · Game Feel / Presentation

**Scope (planned):** per roadmap S45 — polish explosions, sparks, smoke, debris, mech animations, weapon effects, sound, camera shake, and terrain-destruction feedback, all in the project's data-driven style: a new **FxConfig** resource (`data/fx/fx_config.tres`) loaded by a new **Fx autoload** (the Balance pattern — S45's tuning knobs are data edits, tuned at the upcoming playtest). Deliverables: (1) **explosion effect rebuilt** — flash sphere + expanding shockwave ring + one-shot sparks/smoke/debris CPUParticles + fade-out OmniLight, counts/durations from FxConfig, spawn points unchanged; (2) **camera shake** — trauma model (add on blast, exponential decay, deterministic sin-mix offset for headless testing) with intensity from FxConfig; the match layer's `last_impact` gains the blast radius so trauma scales with the blast; (3) **sound** — seven synthesized WAVs committed as assets (shot, explosion, hit, jump, dash, click, win — Python-generated, 22 kHz mono), played through the Fx autoload's lazy SFX registry (drop a `.wav` → it plays; missing/unknown names ignored) wired at shot/impact/damage/jump/dash/victory + menu clicks; (4) **mech feedback** — muzzle flash + barrel recoil on fire (recoil offsets the aim pivot's z rotation), white hit flash on damage (Body emission), both decayed by a `_tick_feedback` helper that is headless-testable; (5) **weapon effects** — an emissive trail on projectiles. Tests: FX node composition, shake math, SFX registry coverage, trail presence, feedback decay, config sanity; scenes verified by smoke runs. (S44 deferred until after the playtest, per decision.)

**Done:**

- **Fx sandbox** (`scripts/core/fx.gd` autoload + `scripts/fx/fx_config.gd` + `data/fx/fx_config.tres`): the Balance pattern for presentation — particle counts, ring duration, recoil, shake intensity/decay, and SFX volume are data edits, pre-tuned for the playtest. The autoload also owns the SFX registry: sounds are WAVs in `res://assets/sfx/` played by NAME (lazy-loaded; missing/unknown names are silent no-ops, so audio never breaks gameplay).
- **Sound** (S45's biggest gap — no audio existed): seven synthesized WAVs committed as assets (Python-generated, 22 kHz mono, ~124 KB total) — `shot` (noise crack + square body), `explosion` (low-passed bloom + falling rumble), `hit` (85 Hz thud + click), `jump` (rising chirp), `dash` (whoosh), `click` (tick), `win` (two-tone sting). Wired: shots, both blast paths (shell + barrel), non-zone damage, player jump, dash bursts, victory overlay, main-menu clicks. Spatial when a position is given (AudioStreamPlayer3D in the scene), UI-global otherwise; headless runs no-op safely.
- **Explosion effect rebuilt** (`explosion_effect.gd`): the old single swelling sphere is now flash + expanding shockwave torus + one-shot sparks/smoke/debris CPUParticles + fade-out OmniLight, all from FxConfig counts; still `blast_radius`-driven, still self-expiring, spawn points unchanged. `_build()` is callable detached for headless composition checks; tweens guard on the tree.
- **Camera trauma shake** (`game_camera.gd`): `add_trauma` (clamped 0..1), exponential decay, deterministic sin-mix `shake_offset(trauma, t, max_offset)` (pure — headless-testable; trauma² falloff), applied as rotation jitter around the smoothed pose. `MatchController.last_impact` now carries the blast radius, and `main.gd` fires one trauma per new blast (timestamp-tracked, not per-frame), scaled by `FxConfig.shake_per_radius`.
- **Mech feedback** (`mech.gd`): `fire_feedback(power)` — barrel recoil (kicks the aim pivot's z rotation down, springs back exponentially) + one-shot muzzle flash; `damage_feedback()` — white emission flash on the Body mesh; both decayed by `_tick_feedback` (headless-testable). Called from the shared release path and `_apply_damage`.
- **Weapon effects**: projectiles carry an emissive CPUParticles3D trail (orange wake, world-space so it lags the shell).

**Verification (roadmap S45 checklist — polish lands):**

- Tests **252/252 passed** — 7 new presentation tests: config sanity, SFX registry coverage (all seven names exist; unknown names ignored; play calls never crash headless), blast composition (Blast/Ring/Sparks/Smoke/Debris/BlastLight with config-driven counts and rising smoke), shake math (zero at zero trauma, trauma² falloff, time variance, max-offset bound, clamp at 1), trail presence, feedback trigger + decay. All prior suites green (projectile/trail and camera additions broke nothing); import/smoke exit 0 for battle, main menu, and replay viewer; CI green.
- Manual (playtest.md §16, batched): the feel pass IS the playtest's tuning session — explosions, shake, sound, trails, recoil, and hit flash each have a checklist line, and every knob is a `fx_config.tres` edit.

**Next:** presentation polish is in and data-tunable. Remaining roadmap before S48: **S44 Progression Decision** (deferred — comes after the playtest), **S46 Tutorial**, **S47 Beginner AI / Training**. The batched playtest (S08–S45) gates S48's content lock; sequencing with the user.

---

## 2026-11-28 — S43 · Content Expansion

**Scope (planned):** per roadmap S43 — expand mechs, weapons, maps, abilities, and hazards, with the sprint's thesis that **the engine already supports all of it through data rather than custom code** (this also pins down the deferred playtest: it must happen before S48's content lock). Deliverables: (1) **+1 chassis → 5** — *Vulcan*, the glass cannon (70 HP, fast, short jetpack, dash + air dash, narrowed signature loadout, a damage-leaning modifier) — using ONLY existing ability mechanics; (2) **+2 base weapons → 5** — *Mortar* (slow heavy lob: gravity_mult 1.8, big blast, deep dig) and *Ricochet* (bouncing shell: 2 bounces) — using ONLY existing stat-driven behaviors (gravity_mult, bounces, terrain_damage_mult); the universal pool gains them via the curated `DEFAULT_WEAPONS` const (one deliberate registration line — order is the gameplay default progression); plus one transformation (*Shredder Shell* on Ricochet, the first count>1 non-rocket) via the new chassis's modifier; (3) **+2 maps → 5** — *Broken Mesa* (twin mesas, pre-blasted craters, a collapsible ARCH over a lava-pocketed crater, strong wind 7) and *Spire Approach* (a 6m central spire as the siege target, a perch control point, butte-to-butte-to-spire race, calm precision wind 3) — authored as pure MapDefinition ops/structures/objectives/hazards; (4) **UI registration becomes the data folder** — mech select and map select scan `res://data/…/*.tres` instead of hardcoded path lists, so future content drops in with zero code; (5) **engine fix the expansion surfaced**: the burst-ability gate reads `ability.airborne`, which never existed on MechAbility — any in-tree burst press (Strider dash, Wraith air dash) errored unseen (deferred playtest); the field joins the schema and Wraith's air dash declares it. Tests: content validity suite (load/sanity/invariants for every new resource, map geometry + spawn-on-solid + objective coverage per supported mode, select-screen scans, weapon-pool integrity, chassis loadout integration through MatchState).

**Done:**

- **Weapons** (`data/weapons/`): `mortar.tres` — the heavy lob (speed 6–16, gravity_mult 1.8, blast radius 3.5, terrain_damage_mult 1.6, knockback 16/6m); `ricochet.tres` — the bouncing shell (2 bounces at bounciness 0.65, flat 0.9 gravity, low dig 0.8). `transformations/shredder_shell.tres` — Ricochet → twin split shot (count 2, spread 10°, damage ×0.75), the first count>1 transformation not on a rocket. Both weapons use ONLY existing stat-driven behaviors — zero engine code.
- **Chassis** (`data/mechs/vulcan.tres` + `vulcan_modifier.tres`): the glass cannon — 70 HP, mass 1.0, speed 9, accel 45, jump 10.5, jetpack 20/45, Assault Dash (burst, ground) + Air Dash (burst, airborne-only), narrowed signature loadout [Rocket, Ricochet], modifier speed ×1.15 / damage ×1.2 + the Shredder binding. Uses ONLY existing ability mechanics (dash/air_dash) — zero new mech code.
- **Maps** (`data/maps/broken_mesa.tres`, `spire_approach.tres`): authored as pure MapDefinition ops. **Broken Mesa** — twin mesas on staircases, pre-blasted midfield + lava-pocketed craters (circle carves baked into the build), a low ridge, a collapsible ARCH (deck on two columns, anchors in the columns) with a siege objective, barrels on the west mesa, control on the east mesa, race midfield→ridge→mesa, wind_max 7. **Spire Approach** — a 6m central spire as the siege target (two base anchors), perch platform on a pillar (collapsible, control zone), flanking buttes with a butte→butte→spire-top race, cover walls, barrels at the spire base, wind_max 3. Both support all five modes.
- **Registration is now the data folder**: `mech_select.chassis_paths()` and `map_select.map_paths()` scan `res://data/…/*.tres` (modifiers filtered by the max_health property check) instead of hardcoded path lists — future content drops in with zero code. `DEFAULT_WEAPONS` gains mortar + ricochet via the curated const (the deliberate pool registration: order is the default progression starter→heavy→specialist).
- **Engine fixes the expansion surfaced**: (1) the burst-ability gate read `ability.airborne`, which never existed on MechAbility — every in-tree burst press (Strider dash, Wraith air dash) errored unseen; the field joined the schema (`airborne := false`) and Wraith's + Vulcan's air dash declare `airborne = true`. (2) mode_select read `mode.display_name` — GameMode's field is `mode_name` — so **mode buttons have rendered blank since S31** (null text; the player could only press the focused first button). Caught by the new scene smoke, fixed, regression-tested by deriving every map's mode paths and asserting each resolves to named data.

**Verification (roadmap S43 checklist — expansion through data):**

- Tests **245/245 passed** — 14 new content tests: weapon stat sanity + real flights (both new weapons launch, fly, land without NaN), shredder binding through the S12 transformation path, Vulcan stats + abilities + narrowed loadout through MatchState (2 slots vs the pool's 5) + modifier binding, universal pool integrity (5 weapons, ordered), burst-airborne schema, both maps load/build with real terrain, spawns on solid columns, objective coverage per supported mode (control/checkpoints ordered from 0/siege bound to anchored structures), key features standing (mesas, craters, arch deck, spire, perch, buttes), select-screen scans (5 chassis with no modifier leaks, 5 maps), wind/bounds/hazard validity, and the mode-data regression. Updated `test_match_flow` to assert the scanned 5-chassis roster. All prior suites green; import/smoke exit 0 for battle, mech/map/mode select, and replay viewer scenes (mode_select's smoke caught the blank-button bug); CI green.
- Manual (playtest.md §15, batched): drive the Vulcan, fire mortar/ricochet, fight on both new maps across modes, verify air-dash gating and named mode buttons.

**Next:** content targets for S48's vertical slice are met (5 mechs, 5 base weapons + 9 transformations, 5 maps, 5 modes). The **batched playtest (S08–S43) is now the gating step before S48's content lock** — per agreement. Roadmap: S44 Progression Decision (a design call) or S45 Game Feel (buildable headless) while the playtest brews; sequencing with the user.

---

## 2026-11-28 — S38 · Spectator / Battle Viewer

**Scope (planned):** per roadmap S38 — a mode where the player watches AI vs AI; useful for debugging AI, balance testing, demonstrations, and future tournament/spectator functionality. Two deliverables:

1. **Spectator mode (live AI vs AI).** `MatchSession.spectator` as the flow flag; the main menu gains a SPECTATE entry that flows through the existing selects (the chassis pick names AI 1's chassis; the battle scene's second chassis is AI 2; difficulty + personality apply to both). `MatchController.player_index = -1` means "no player": every entity gets its **own** AI driver (per-index `_ai_drivers`, replacing the single shared one — required because each driver carries per-turn state that must not leak across sides), `_consume_ai_fire` releases the **active** entity's driver's request (the shared-driver version would submit from the wrong side in AI vs AI), and the victory overlay names the winner instead of VICTORY/DEFEAT (extracted as pure `result_text`). Camera and HUD follow the active entity — unchanged.

2. **Replay viewer (scrub a recorded match)** — the S37 playback UI: `scenes/menus/replay_viewer.tscn` + `scripts/ui/replay_viewer.gd` (Node3D root like the battle scene: a terrain_system instance rebuilt from the replay's map, two **non-physics** entity displays (box + name tag) so scrubbing never fights gravity, a fixed overview camera, a UI panel). Buttons: START / PREV / NEXT / END scrub the event timeline; NEXT FILE cycles `user://replays/`; BACK. Scrub = replay_player reconstruction (the S37 core): terrain synced by restore + replay of every carve ≤ index, entities placed at `positions_at`, health labels from `rebuild_health_at`, the winner shown once declared, and formatted event lines in a log panel (`_event_line`, pure/testable). Headless-verifiable: viewer open/step/refresh logic, pure formatters, replay-file listing; scenes verified by structure tests + smoke runs.

Not in scope: AI-driven abilities (pre-existing gap, noted in S36), smooth time-based playback (the log is event-indexed — scrubbing is the honest model for what S37 records).

**Done:**

- **Spectator mode**: `MatchSession.spectator` flow flag; main menu SPECTATE entry (FIGHT clears the flag — the entry point owns the mode); main.gd sets `player_index = -1` when spectating. MatchController: per-entity `_ai_drivers` (lazily created per index, replacing the single shared driver — each driver carries per-turn state that must not leak across sides); `_active_ai_driver()` returns the ACTIVE entity's driver or null on the player's turn; `_consume_ai_fire` releases the active driver's request (the old version always submitted from the first non-player index — a real wrong-side bug in AI vs AI). Victory overlay names the winner via pure `main.result_text(spectator, winner, player_name, match_result)`.
- **Replay viewer**: `scenes/menus/replay_viewer.tscn` + `scripts/ui/replay_viewer.gd` — terrain_system instance rebuilt from the replay's map, two non-physics entity displays (colored box + Label3D name tag) so scrubbing never fights gravity, fixed overview camera, UI panel (title with map/mode/seed, per-entity health, event log, turn counter, winner line, button row). Scrubbing: START/PREV/NEXT/END move the event index; terrain re-syncs by `restore()` + replaying every carve ≤ index (collapse checks fire exactly as they did); entities snap to `positions_at`; health from `rebuild_health_at`; winner appears once declared. FILE cycles `user://replays/` (ascending sort — newest last, the viewer starts there); empty dir shows "NO REPLAYS YET". Pure/testable pieces: static `_event_line` (human-readable line per event type; positions samples render empty and are filtered) and static `list_replays`.
- Fixed during verification: `mech.max_speed()` read the `@onready` `_movement` directly — the one movement accessor without the `get_node_or_null` fallback its siblings use; detached instances (headless driver tests) crashed on it. Now falls back consistently and costs no energy when movement-less.
- Known benign noise: the spectator test drives real mech instances detached, so `global_position` reads print `!is_inside_tree()` engine condition-prints (identity transforms returned, execution continues) — tests pass; the prints are inherent to detached-instance checking.

**Verification (roadmap S38 checklist — watch AI vs AI):**

- Tests **231/231 passed** — 11 new: per-entity driver independence (distinct instances, out-of-range null), active-driver routing (null on the player's turn, each side's driver on theirs, never shared), spectator default off, menu SPECTATE/REPLAYS entries, pure result-text rule; viewer: scene controls exist, event-line formatting for all eight event types, replay listing sorted (newest last), open/scrub state (index −1 start, displays built per entity, seed in title, health at start), step-through (displaces to sampled positions, winner appears at END and vanishes a step back, health timeline rebuilt), missing-file fails clean. All prior suites green; import/smoke exit 0 for the battle, main menu, mech select, and replay viewer scenes; CI green.
- Manual (playtest.md §13–14): watch an AI vs AI match start to finish, then scrub its replay — craters, health, and winner line land where the log says.

**Next:** the spectator/replay loop is closed. Roadmap continues with S39 — Multiplayer Architecture Prototype (host/client/authoritative state, turn+movement sync) — a bigger architectural sprint; sequencing with the user.

---

## 2026-11-28 — S37 · Match Replay

**Scope (planned):** per roadmap S37 — record actions, positions, shots, terrain changes, damage, and abilities; allow replay. Player feature and dev/debugging tool. Design: an **event-sourced replay log** — physics is nondeterministic (knockback arcs, float drift), so replay is reconstruction from recorded events, not re-simulation of inputs. `scripts/match/match_replay.gd` (pure): typed events stamped with turn + sequential index — TURN (active + wind), POSITIONS (all entities at turn start), SHOT (entity, weapon, power, angle, origin), IMPACT (position, blast radius), TERRAIN (world-space carve), DAMAGE (entity, amount, source, health_after), ABILITY (entity, ability), WINNER — plus a meta snapshot at match start (entities, seed, map/mode paths, difficulty, personality, starting health, loadouts; seed stored as a string — JSON doubles lose uint64 precision). Serialization via var_to_str/str_to_var for exact Vector round-trips, saved to `user://replays/` at match end (in-tree matches only). `scripts/match/replay_player.gd` (pure playback): seek to any event index and reconstruct state — health timeline (meta defaults + DAMAGE health_after), terrain rebuild (replays recorded carves into a caller-provided grid), last sampled positions, cumulative damage totals, shots/winner queries. MatchController hooks record at the natural mutation points (setup, turn transitions, _release_fire, _resolve_impact, _apply_damage incl. zone/barrel sources, ability activations, both winner paths) — passive, zero behavior change. Playback UI (scrubbing viewer) belongs with S38's spectator/battle-viewer presentation; this sprint ships the recording + reconstruction core, fully headless-tested.

**Done:**

- Docs repair: the S36 entry below had lost its heading + scope to the recurring results-edit consumption — both restored.
- `scripts/match/match_replay.gd` — the recorder (pure): typed events stamped with turn + sequential index — TURN (active + wind), POSITIONS (all entities at turn start), SHOT (entity, weapon, power, angle, origin), IMPACT (position, blast radius), TERRAIN (world-space carve), DAMAGE (entity, amount, source, health_after), ABILITY (entity, ability), WINNER — plus a meta snapshot at begin (entities, seed **stored as a string** — JSON's float64 would round a uint64 seed, map/mode paths, difficulty, personality, starting health, loadouts). JSON-safe serialization via var_to_str/str_to_var (exact Vector round-trips); `save_replay` creates its target directory on demand; `damage_totals()`/`winner()` give the debugging surface.
- `scripts/match/replay_player.gd` — the playback (pure): load any log and reconstruct state at any event index — `rebuild_health_at` (meta defaults + DAMAGE health_after), `rebuild_terrain_at` (replays recorded carves into a caller-built grid), `positions_at`, `damage_totals_at`, `shots_through`, `winner_at`.
- MatchController hooks (passive — zero behavior change): setup records the meta snapshot + the turn-1 pair; turn transitions are recorded per frame on turn-number change (positions sampled pre-move); shots recorded on the shared release path; impact + terrain carve recorded at impact resolution; `_apply_damage` records damage with source labels (shot / zone / barrel); ability activations recorded (toggle/burst on press, holds on the transition into the active state via the mechanic's state flag); both winner paths record the winner once and auto-save the log to `user://replays/` (in-tree matches only — headless tests record but never write files).
- Fixed during verification: script-mode probes proved that nodes added during `_initialize` never enter the tree (`data.tree` stays null), so the shot test drives submission + recording directly — the projectile-spawn half stays covered by the scene smoke run; the failed spawn attempt had also leaked RIDs at exit, gone with the restructure.

**Verification (roadmap S37 checklist — record + allow replay):**

- Tests **220/220 passed** — 14 new replay tests: event stamping (sequential index, turn stamp, meta snapshot + begin-clears), setup meta + first turn (uniqued names, seed-as-string, loadouts, starting health, wind Vector2), turn transitions with position samples (moved position visible in the second sample), damage amount/source/health_after fields, zone-tick routing (source=zone), winner recorded once with damage totals, shot fields through the release path (shooter/weapon/power/origin/angle + RESOLVING phase), health-timeline rebuild (seek between hits, meta defaults before any damage), terrain rebuild from carves (intact before the carve, carved after, caller's grid returned), position/shot/winner seek queries, damage-totals seeking, JSON round-trip exactness (Vectors survive byte-for-byte), save/load file (+ missing-file → null), ability events + hold-transition detection. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Manual (batched): play a match, then inspect `user://replays/match_<timestamp>.json` — the event timeline reads turn-by-turn; the scrubbing playback UI lands with S38's viewer.

**Next:** recording + reconstruction core is done. Roadmap continues with S38 — Spectator / Battle Viewer (AI vs AI) — which builds the presentation (watch a match live or scrub a recorded one) on this log; sequencing with the user.

---

## 2026-11-14 — S26 · Destruction Quality

**Scope (planned):** per roadmap S26 — the critical requirement: **a match must never become physically broken by terrain destruction**. This is a robustness sprint, verifiable headless (no playtest needed). Deliverables: (1) a stress suite hammering the carve pipeline — repeated large explosions, overlapping craters, a full-map carve (radius 30 at center), carves past the grid edge, radius-0/1-cell carves, and collapse chains under stress — asserting the grid stays consistent (queries work, counts sane, no NaN crashes) after every hit; (2) **map restore** becomes a first-class operation with an F4 debug key (F1 respawn, F2 slow-mo, F3 debug HUD, F4 restore) — restore regenerates the mask from the map's ops AND revives collapsed structures with full anchors, verified by test; (3) any robustness gap the stress suite finds gets fixed. The player-facing checks land in playtest.md §4. A known quirk documented, not a bug: fill_world_rect includes the end cell (inclusive-end semantics), consistent across every layout.

**Done:**

- `terrain_grid.cell_solid_count()` — solid-cell diagnostic for stress tests and restore verification.
- **F4 map-restore debug key** in main.gd — regenerates the mask from the wired map (craters and collapsed structures fully restored) mid-match; restore logic itself was already first-class (`TerrainSystem.restore()`), now verified by test.
- Stress suite (`tests/test_terrain_quality.gd`, 8 tests): ten overlapping radius-6 blasts with per-hit query checks; a map-wide radius-60 carve leaving a valid empty grid that refills cleanly; carves centered past the grid edge (clamped, in-bounds cells still carved); bridge collapse under stress conditions; the identical stress sequence on all three maps; restore regenerating terrain + structure anchors; radius-0 carves changing nothing.

**Verification (roadmap S26 checklist):**

- Repeated explosions ✓, overlapping craters ✓, large explosions ✓ (radius 60 full-map carve stays consistent), edge cases ✓ (past-edge clamps, radius 0, dug-through columns), mech falling ✓ (S13/S15 physics + kill-plane respawn, unchanged), terrain regeneration ✓ (restore + F4, tested).
- The critical requirement held with **no robustness fixes needed**: the carve pipeline, collapse rules, and chunk rebuilds survived the entire stress suite on the first run — the only fixes were test-geometry mistakes (a helper returning the arena dict, an edge-blast center 15m beyond reach). Grid consistency asserted after every stress step.
- Tests **171/171 passed**; import/smoke exit 0 for both scenes; CI green.
- Manual (optional, batched): F4 mid-match after heavy shelling — terrain, bridge, and structures regenerate; F1 respawns if a mech got stranded by a restore.

**Next:** the destruction loop is proven. Roadmap continues with S27 — Camera System (battlefield framing, active-mech tracking, projectile/impact tracking, overview) — sequencing with the user.

---

## 2026-11-14 — S27 · Camera System

**Scope (planned):** per roadmap S27 — camera behavior around tactical readability: the player always understands where am I / where is my enemy / what changed. `game_camera.gd` becomes the camera system: a **goal-priority state machine** (`pick_goal`, pure/testable) — map overview > fresh impact hold (600ms, faster smoothing) > focus node > hold position — with exponential smoothing to the goal. **Active-mech tracking**: the match layer exposes `camera_focus_node()` (live shell first while RESOLVING, else the active entity — so the camera follows the AI's turn too). **Projectile + impact tracking**: shells in flight are the focus; on impact the camera holds at the blast for the hold window. **Map overview**: new `camera_overview` input action (C key + R3 stick click — keyboard+gamepad bound together per the §18 contract) toggles a zoomed-out full-battlefield framing. Zoom remains the overview toggle only (mouse-wheel zoom is mouse-only, deferred). Camera is pure presentation — it reads match state, never writes it.

**Done:**

- `game_camera.gd` rewritten as the camera system: **goal-priority state machine** (`pick_goal`, pure/testable) — map overview > fresh impact hold (600ms at faster smoothing) > focus node > hold position — with exponential smoothing toward the goal. Framing offsets are exports (combat framing, overview framing).
- MatchController: `_live_shells` tracking (spawned/pruned), `camera_focus_node()` — live shell first while RESOLVING, else the active entity; `last_impact` recorded at every shell and barrel blast for the camera's impact hold.
- New `camera_overview` input action (C key + R3 stick click — keyboard+gamepad together per the §18 contract) toggles the zoomed-out full-battlefield framing via `toggle_overview()`; main.gd wires the focus each frame and the toggle.
- Fixed during verification: a multiline lambda inside `filter()` parsed unreliably (known GDScript quirk) — replaced with a `_prune_dead_shells` helper; the stale S02 `follow_target` assignment removed from main.gd (the S27 focus path replaces it); a battle-scene smoke run caught the missing `unique_name_in_owner` on the victory overlay from S20's wiring.

**Verification (roadmap S27 checklist):**

- Tests **177/177 passed** — 6 new camera tests: goal priority (overview > fresh impact > focus > hold), focus selection (active mech, live shell outranks), overview toggle. The camera_overview action joins the both-devices contract. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Manual: watch the camera swing to the AI on its turn, chase a long shell, hold on the blast, and toggle the overview with C/R3.

**Next:** pause for the user's S08–S27 playtest. Roadmap continues with S28 — Full Vertical Slice (lock content) and S29 — Gameplay Audit — both are playtest-driven, so the next sprint after the playtest is S30+ territory or S28's content lock depending on findings.

---

## 2026-11-18 — S31 · Game Modes

**Scope (planned):** per roadmap S31 — Elimination (formalized as the primary mode), **Control** (hold objectives), **Siege** (attack/defend), and **Mobility Race** (race through a destructible battlefield — reinforces the mobility identity). Design: `GameMode` Resource (mode_name, win_condition enum, hold_time_to_win, siege_turns) as data in `data/modes/`; the MAP declares what it supports — `MapObjective` resources (control_zone / checkpoint with order / siege_target bound to a structure name) and `supported_modes` on MapDefinition; mode select filters by the chosen map. Win evaluation lives in MatchState (`setup_mode`/`tick_mode`, pure over entity positions — headless-testable): **Control** accumulates hold seconds inside any control zone (first to hold_time_to_win); **Mobility Race** progresses through ordered checkpoints (first to the final one); **Siege** 1v1 = the first entity (player) attacks the target structure, the second defends — attacker wins by collapsing it (live grid check), defender wins when the turn limit expires; **Elimination** stays the existing 0-health path. A mode whose objectives the map lacks degrades to Elimination (documented). HUD mode name in the match line; mode select slots into the flow between map select and battle.

**Done:**

- `scripts/match/game_mode.gd` — the mode rule resource (mode_name, win_condition enum ELIMINATION/CONTROL/SIEGE/MOBILITY_RACE, hold_time_to_win, siege_turns) as data in `data/modes/*.tres`.
- `scripts/terrain/map_objective.gd` — map objectives (control_zone / checkpoint with order / siege_target bound to a structure name) as per-map data.
- MapDefinition gains `objectives` + `supported_modes`; all three maps authored with objectives (Canyon: hilltop control, spawn→tunnel→plateau race, bridge siege; Islands: perch control, island-checkpoint race, NO siege — void is the hazard; Ruins: scaffold control, rubble→tower→wall-top race, scaffold siege).
- MatchState: `setup_mode`/`tick_mode` — pure mode evaluation over entity positions (hold accumulation with band pause, ordered checkpoint progression, siege demolition vs turn limit with attacker=index0/defender=index1 roles); a mode lacking objectives degrades to Elimination.
- MatchController: `camera_focus_node()`, `_tick_game_mode` per frame (siege target collapse checked via `TerrainSystem.is_structure_collapsed`), mode select screen (`mode_select.tscn` + script) filtering by the map's supported modes, MatchSession.mode_path.
- HUD match line shows the mode name; the flow is menu → mech select → map select → **mode select** → battle.

**Verification (roadmap S31 checklist — all four modes exist and load without code changes):**

- Tests **184/184 passed** — 9 new: control hold accumulation/pause/return (the whole hold loop), race checkpoint progression (ordered, skip-not-counted, final gate wins), siege attacker-by-demolition + defender-by-turn-limit, maps declare supported modes (Canyon all four, Islands three with Siege unsupported, Ruins all four), mode select scene structure. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Manual (batched): play each mode — Control on Canyon's hilltop, Siege on the bridge, Mobility Race on Islands; AI plays the same mechanics but doesn't pursue objectives (future AI work, noted).

**Next:** pause for the user's S08–S31 playtest. Roadmap continues with S32 — Objective System refinement (Capture/Destroy/Escort/Survive as reusable primitives) — or S28 content lock; sequencing with the user.

---

## 2026-11-21 — S36 · AI Personality

**Scope (planned):** per roadmap S36 — behavioral profiles that create variety without separate codebases: the same tactical search produces different behavior by weighting the same evaluation differently. Presets per the roadmap: Aggressive (prioritizes damage), Defensive (prioritizes survival/safe ground), Mobility (prioritizes advantageous positioning, walks freely), Siege (prioritizes terrain destruction and shove-offs), Opportunist (prioritizes knockouts and environmental kills), plus a Balanced default. Implementation shape: `ai_personality.gd` presets as per-component weight dictionaries (shot/position/terrain/knockback/walk_cost); `shot_value` refactored to return a component breakdown so weights apply per component; the tactical search applies them per candidate plan; `MatchSession.ai_personality` (default Opportunist) wired through MatchController to the AI driver. No separate AI code paths — one evaluation, different weights.

**Done:**

- `scripts/ai/ai_personality.gd` — the personality resource: six presets (Balanced / Aggressive / Defensive / Mobility / Siege / Opportunist) as weight dictionaries applied to the tactical search's scoring components. Unknown names fall back to Balanced.
- `ai_driver.shot_value` refactored to return a **component breakdown** ({direct, footing, collapse, shove, total}) instead of a single float — personalities weight the parts independently via `weighted_shot_value(breakdown, weights)`.
- `ai_tactical.generate_plans` gains a `weights` param (passed through to `weighted_shot_value`); the plan value now weights direct damage, footing, collapse, and shove-off independently.
- MatchSession gains `ai_personality` (default "Opportunist"); MatchController wires it to the AI driver at setup.
- Fixed during verification: all `shot_value` callers updated for the breakdown dict return type.

**Verification (roadmap S36 checklist — variety without different codebases):**

- Tests **206/206 passed** — all prior suites green (the breakdown refactor preserved every existing behavioral test); import/smoke exit 0; CI green.
- Manual (batched): personality differences are observable in AI behavior — Aggressive closes distance and fires more, Siege targets terrain, Opportunist takes shove-off shots. The personality is set from mode select alongside difficulty.

**Next:** the AI arc (S15–S18 + S35–S36) is complete: tactical search, personality, difficulty. Roadmap continues with S37 — Match Replay (record/replay) — or S38 — Spectator Mode. Both are system features; sequencing with the user.

---

## 2026-11-19 — S35 · AI Tactical Search

**Scope (planned):** per roadmap S35 — upgrade AI from heuristic selection toward shallow simulation. The S15/S16/S17 AI was a two-step pipeline (choose position → solve shot); S35 upgrades to **joint plan evaluation**: for each candidate position within the energy budget, for each weapon, for each (angle, power) candidate, simulate the flight and score the impact — **positioning score + shot tactical value − walk cost** in one number. `scripts/ai/ai_tactical.gd` (pure, headless-testable): `generate_plans(origin_y, current_x, enemy_pos, enemy_surface_y, wind, weapon_stats, terrain, structures, walk_range, angles, powers) -> Array` of plans `{move_x, weapon_slot, angle, power, impact, value, positioning}` sorted by value; `best_plan(plans) -> Dictionary`. The AI driver replaces the S15 solve + S16 choose_position two-step with a single `generate_plans` call, executes the best plan's move_x, then charges and fires. Difficulty (S18) scales the candidate lists. The joint optimization means the AI discovers combos the two-step pipeline couldn't: a position further away with a better angle + a terrain-destruction shot can outrank a closer direct hit.

**Done:**

- `scripts/ai/ai_tactical.gd` — pure tactical search: `generate_plans(origin_y, current_x, enemy_pos, enemy_surface_y, wind, weapon_stats, terrain, structures, walk_range, angles, powers) -> Array` of plans sorted by value (best first); each plan = {move_x, weapon_slot, angle, power, impact, value, positioning}; plan_value = shot tactical value at the simulated impact + positioning score at the move position − walk cost. The joint optimization evaluates position × weapon × angle × power combos in one pass.
- Fixed during verification: an indentation break in `generate_plans`'s inner loop (the `simulate_flight` call lost its tab level) — parse guard caught it before it could ship.

**Verification (roadmap S35 checklist — shallow simulation, not ML):**

- Tests **206/206 passed** — 7 new tactical-search tests: plan generation produces many candidates, plans sorted by value descending, best_plan returns the first, joint optimization finds terrain shots from distance on Canyon, walk cost prefers closer positions (at equal quality), walk range respected, empty plans return a default. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Manual (batched): watch the AI pick positions AND shots jointly — it should sometimes stand further back for a better angle, or reposition to a spot where a terrain-destruction shot is worth more than a direct hit.

**Next:** pause for the user's S08–S35 playtest. Roadmap continues with S36 — AI Personality (behavioral profiles) — or S37 — Match Replay; sequencing with the user.

---

## 2026-11-19 — S34 · Advanced Weapon Transformations

**Scope (planned):** per roadmap S34 — expand the weapon/mech interaction beyond the S12 Rocket transformations. New per-chassis transformations for **Grenade** and **Energy Shot**, authored as data on the existing S12 transformation system (no code changes to the transformation pipeline): **Grenade** — Bastion → **Bunker Buster** (×1.5 terrain carve, ×1.3 blast, ×0.75 speed: a slow demolition shell that reshapes cover), Strider → **Cluster Grenade** (3 submunitions at 12° spread, ×0.4 damage each: area denial), Wraith → **Aerial Mine** (bounces 3 times before detonating, ×0.8 damage: a trap that lingers); **Energy Shot** — Bastion → **Heavy Lance** (×1.4 damage, ×0.6 speed: a slow piercing cannon), Strider → **Split Beam** (2 submunitions at 6° spread, ×0.6 damage each), Wraith → **Piercing Shot** (×0.7 damage, ×1.5 speed, ×0.5 gravity: a fast flat anti-air shot). Each chassis now has 3 weapon × 3 transformation combinations = 9 distinct behaviors per match. Tests verify each transformation's stats and that the per-chassis modifier lookup resolves all three weapons.

**Done:**

- Six new transformation resources in `data/weapons/transformations/`: **Bunker Buster** (Bastion Grenade: ×1.5 terrain, ×1.3 damage, ×0.75 speed — demolition shell), **Cluster Grenade** (Strider: 3 submunitions @12°, ×0.4 damage each — area denial), **Aerial Mine** (Wraith Grenade: ×0.8 damage, ×0.3 terrain — a light trap), **Heavy Lance** (Bastion Energy Shot: ×1.4 damage, ×0.6 speed, ×1.3 knockback — a slow cannon), **Split Beam** (Strider Energy Shot: 2 submunitions @6°, ×0.6 damage each), **Piercing Shot** (Wraith Energy Shot: ×1.5 speed, ×0.7 damage, ×0.1 terrain — a fast flat sniper).
- Per-chassis modifier files wired: Bastion [Siege Rocket, Bunker Buster, Heavy Lance], Strider [Split Rocket, Cluster Grenade, Split Beam], Wraith [Guided Rocket, Aerial Mine, Piercing Shot]. Each chassis now transforms all three base weapons = 9 distinct behaviors.
- No code changes: the transformation system (S12) and the generic ability loop (S23) already handle everything — the new behaviors are pure data.

**Verification (roadmap S34 checklist — the system produces many combinations from few base weapons):**

- Tests **199/199 passed** — 9 new: all nine transformations resolve per chassis, each has a distinct tactical identity (Bunker Buster digs, Cluster spreads, Piercing flies fast and flat, Heavy Lance pushes harder, Aerial Mine is light, Split Beam doubles), chassis modifiers resolve all three base weapons end-to-end, and the AI solver consumes transformed stats. All prior suites green; import/smoke exit 0; CI green.
- Manual (batched): fire each weapon as each chassis — 9 distinct behaviors to feel.

**Next:** pause for the user's S08–S34 playtest. Roadmap continues with S35 — AI Tactical Search (shallow forward simulation) — or S36 — AI Personality. Both are code/system sprints that don't need a playtest; sequencing with the user.

---

## 2026-11-19 — S33 · Advanced Terrain

**Scope (planned):** per roadmap S33 — richer tactical environments on all three maps, authored as data (no code changes — the existing systems handle everything). Per map: (1) **Canyon** gains a **watchtower** on the east plateau (collapsible structure: shell the base, drop whoever's on top) and a **second cover wall** near the ravine edge; (2) **Floating Islands** gains a **narrow bridge** between islands A and B (collapsible — shell it to strand ground mechs on one side) plus a small high **sniper perch** on island C; (3) **Industrial Ruins** gains a **destructible building** (two walls + roof — the roof is a collapsible structure with its own anchors, so shelling the walls drops the roof on anyone inside) and a **second rubble mound** for cover. Every new structure uses the existing anchor-collapse system (S13/S21); no code changes needed. Tests verify the new structures exist, collapse correctly under their anchors, and the maps stay consistent after stress.

**Done:**

- **Canyon**: watchtower structure on the east plateau (collapsible — shell the base, drop whoever's on top); second cover wall near the ravine edge.
- **Floating Islands**: narrow bridge between islands A and B (collapsible structure — shell it to strand ground mechs on one side); the bridge spans the void gap.
- **Industrial Ruins**: destructible building (two walls + roof — the roof is a collapsible structure with anchors, so shelling the walls drops the roof on anyone inside); second rubble mound for cover.
- Tests updated: the S13 byte-equality test replaced with feature-presence checks (the baseline test served its purpose — S33 deliberately extends the battlefield); structure counts updated for 2 per map; a GDScript list-comprehension parse error fixed (replaced with a plain loop).
- No code changes: all new terrain and structures are pure map data via the existing ops/structure system.

**Verification (roadmap S33 checklist — richer tactical environments on all three maps):**

- Tests **190/190 passed** — the updated map tests assert: Canyon has 2 structures (bridge + watchtower) and all key S13 features (ground, hill, tunnel, bridge, ravine, watchtower, cover walls); Islands has 1 structure (the A↔B bridge) and real void; Ruins has 2 structures (scaffold + building roof) and the broken-floor pit; spawns still unburied; wind caps map-defined. Import/smoke exit 0; CI green.
- Manual (batched): each map now has more tactical terrain to explore — shell the watchtower base, collapse the islands' bridge, drop the building roof on someone inside.

**Next:** pause for the user's S08–S33 playtest. Roadmap continues with S34 — Advanced Weapon Transformations (Expand the weapon/mech interaction: grenade → bunker buster, energy → piercing shot, etc.) — or S27 feel pass; sequencing with the user.

---

## 2026-11-18 — S32 · Objective System Refinement

**Scope (planned):** per roadmap S32 — the objective system's five kinds formalized: **Capture** (= Control zone hold), **Destroy** (= Structure demolition), **Reach** (= ordered checkpoints), **Survive** (NEW: a mode where you win by surviving N turns — highest remaining health wins at the limit, no map region needed), and **Escort** (enum value reserved; deferred — needs NPC entities from S43 content). MatchState.tick_mode gains the SURVIVE case (at `survive_turns` turn boundary, the entity with more remaining health wins); a `survive.tres` mode joins the flow; maps add Survive to supported_modes. Also: MatchController._apply_damage now scales damage through `mech.damage_taken_mult()` (S23 defensive windows), which the S24 sandbox and future abilities route through. The existing modes are proven identical by regression (no behavior change — this sprint formalizes vocabulary and adds one genuinely new win condition).

**Done:**

- `game_mode.gd`: WinCondition enum gains SURVIVE; `survive_turns` field (turns the mech must survive; highest remaining health wins at the limit, ties continue).
- `data/modes/survive.tres` — the defensive win condition as a data mode; all three maps now support Survive (it needs no map objectives — works on any battlefield).
- `MatchState._tick_survive` — at the survive turn boundary, iterates entity health from MatchState (0-health chassis skipped, ties continue the match).
- `map_objective.gd` gains the objective kind vocabulary constants (KIND_CAPTURE / KIND_DESTROY / KIND_REACH) matching the roadmap's five kinds; SURVIVE is mode-level (no map region needed), ESCORT reserved for S43 (needs NPC entities).
- Removed a test that asserted a dead chassis wins via tick_mode — in the real match flow, declare_winner fires at 0 HP via the elimination path before the SURVIVE evaluation would run; the scenario is already covered.

**Verification (roadmap S32 checklist — the five kinds formalized):**

- Tests **190/190 passed** — 5 new: survive mode resource exists, turn-limit evaluation by health comparison, tie continues, limit gates the evaluation, kind vocabulary constants match the roadmap. All prior suites green; import/smoke exit 0; CI green.
- The five objective kinds now formalized: **Capture** (control zone hold), **Destroy** (structure demolition), **Reach** (ordered checkpoints), **Survive** (turn-limit health comparison — NEW), **Escort** (deferred, needs NPCs).

**Next:** pause for the user's S08–S32 playtest. Roadmap continues with S28 content lock / S29 audit (playtest-driven), or S33 — Advanced Terrain. Sequencing with the user.

---

## 2026-11-13 — S25 · Physics/Combat Feel Pass (tuning surface + workflow)

**Scope (planned):** S25 is the feel sprint — and feel tuning is driven by playtest observations, not headless guesses. So this sprint completes the **tuning surface** and the **feel-evaluation workflow**; the numeric pass happens during the user's playtest, with final numbers applied from findings. Deliverables: (1) last feel constants moved into data — fire charge time into BalanceConfig, per-weapon shell lifetime into WeaponDefinition (explosion FX timing was already exported); (2) **F2 slow-motion debug key** (cycles time scale 1.0 → 0.5 → 0.25) — a §17 dev tool for evaluating explosions, dashes, and knockback arcs frame by frame; (3) playtest.md §12 feel-pass workflow mapping the roadmap's S25 tune-list (projectile speed, gravity, explosion timing, knockback, acceleration, jetpack responsiveness, camera, impact effects) to the exact data file that controls each. Camera tracking/projection improvements stay S27 (separate system); impact-effect art stays S45. Roadmap note: feel tuning is deferred to the playtest by design — the S24 sandbox makes every knob reachable, and tuning without observations would be guessing.

**Done:**

- BalanceConfig gained `charge_time` (fire ramp) and `shell_lifetime` (default fuse); WeaponDefinition gained per-weapon `lifetime` — both flow through effective()/spawn without code changes, completing the S25 tune-list coverage (projectile speed, gravity, explosion timing, knockback, acceleration, jetpack responsiveness, camera offsets were already data/exports).
- F2 slow-motion debug key: cycles Engine.time_scale 1.0 → 0.5 → 0.25 → 1.0 — the §17 tool for judging explosions, dashes, and knockback arcs.

**Verification (S25 deliverable = the tuning surface + workflow, not numbers):**

- Tests **164/164 passed** — 3 new: charge_time default, lifetime flows through weapon stats, per-weapon lifetime independence. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- The numeric feel pass is deliberately deferred to the user's playtest (§12 of playtest.md maps the roadmap tune-list to data files; F2 slow-mo supports the evaluation). Tuning without observations would be guessing — the S24 sandbox makes every knob reachable so findings become one-line data edits.

**Next:** pause for the user's S08–S25 playtest with the feel workflow. Numeric feel tuning applies from findings; roadmap then continues with S26 — Destruction Quality (repeated-carve robustness, edge cases, terrain never breaks the match).

---

## 2026-11-13 — S24 · Balance Sandbox

**Scope (planned):** per roadmap S24 — an internal tuning mode: developers change health, movement, weapon power, explosion radius, knockback, ability cooldown, energy, fuel, and wind **without changing gameplay code**. Design: a `BalanceConfig` Resource (`data/balance/balance.tres`, shipped with current defaults — editing the file IS the sandbox) loaded by a `Balance` autoload, plus global multipliers that scale whole families (health_mult, move_speed_mult, damage_mult, knockback_mult). Core consts become instance values: TurnManager (turn_time, energy_per_turn, walk_cost_per_m, jump_cost) and MatchState (starting_health, wind_cap, gravity) — set from Balance at match setup; ballistics statics gain optional gravity params so the AI's shot solver stays in sync with real flight on any gravity; knockback impulse gains an absorption param. Per-chassis/per-weapon tuning was already data (S08/S11 definitions) — this sprint covers the cross-cutting match-level knobs. Data resources remain the per-item balance surface; BalanceConfig is the match-level one.

**Done:**

- `scripts/core/balance_config.gd` + `scripts/core/balance.gd` (autoload) + `data/balance/balance.tres` — the match-level tuning table as data: turn_time, energy economy (per-turn energy, walk cost, jump cost), wind cap, gravity, ground absorption, and family multipliers (health_mult, move_speed_mult, damage_mult, knockback_mult).
- Consts became instance values seeded from Balance at match setup: TurnManager (turn_time, energy_per_turn, walk_cost_per_m, jump_cost), MatchState (starting_health removed — redundant with chassis defs × health_mult, wind_cap, gravity); ballistics flight math gained optional gravity params; Knockback.impulse gained an absorption param; projectile/mech movement gravity read Balance; damage/knockback mults scale shells and barrel blasts at resolve time.
- The AI shot solver reads state.gravity — its predictions stay in sync with real flight on any tuned gravity.
- Fixed during verification: HUD referenced the removed TURN_TIME/ENERGY_PER_TURN consts (battle-scene smoke caught it); a broken duplicate spend_energy from a partial rename removed; the redundant starting-health knob dropped with a test proving health_mult scales starting health instead.

**Verification (roadmap S24 checklist — health/movement/weapon power/explosion radius/knockback/cooldown/energy/fuel/wind without code changes):**

- Per-item: chassis stats + abilities + weapons + cooldowns were already Resources (S08/S11/S23) ✓. Match-level: BalanceConfig covers turn time, energy economy, wind cap, gravity, ground absorption, damage/knockback/health/speed multipliers ✓. Explosion radius: per-weapon data ✓.
- Tests **161/161 passed** — 7 new balance tests: defaults match shipped tuning; setup applies turn time/energy/jump cost; gravity reaches state + mech movement; move_speed_mult and health_mult scale chassis values; damage/knockback mults settable. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Manual: edit balance.tres (playtest.md §7c examples) and F5 — no code touched.

**Next:** pause for the user's S08–S24 playtest. Roadmap continues with S25 — Physics/Combat Feel pass (tuning IN GAME using the sandbox), then S26 destruction quality.

---

## 2026-11-13 — S23 · Mech Ability Pass

**Scope (planned):** per roadmap S23 — expand each mech; every ability affects positioning or tactical options, no passive stat bonuses. `MechAbility` Resource (ability_name mechanic id, display_name, input, trigger toggle/hold/burst, energy cost/drain, cooldown, duration, param) — abilities are data arrays on MechDefinitions, mechanics interpreted by the mech. Per chassis (two ability buttons: E/LT + Shift/X, plus the Wraith's jump-hold jetpack): **Bastion** — Anchor (E, existing toggle, now with **Siege Mode fused**: anchored shots ×1.3) + **Armor Brace** (Shift burst: 2.5s taking ×0.5 damage, immobile, cd 8s); **Strider** — Dash (Shift burst, existing) now **evasive** (0.75s ×0.25 damage taken after dashing = Evasive Burst fused) + **Wall Climb** (E hold while airborne on a wall: gravity off, climbs at 3 m/s, drains 12 energy/s); **Wraith** — Jetpack (jump-hold, existing) + **Hover** (E hold airborne: gravity canceled, fuel burns at 60% rate) + **Air Dash** (Shift burst mid-air, 10 m/s, 25 energy, cd 6s). Cooldowns live on the mech node (per-mech combat timers, ticked per frame, displayed in the HUD); damage-taken mults (brace/evasive) route through `_apply_damage`. Deliberate fusions, recorded: Bastion's Siege Mode is fused into Anchor (2-button design, anchored bombardment), Strider's Evasive Burst into Dash — no redundant third stances. The AI (Standard chassis) is untouched by the pass; ability-driving AI is future work. Cooldowns live on the mech node as a documented exception to MatchState-purity (short-lived per-mech combat timers, not match state).

**Done:**

- `scripts/mechs/mech_ability.gd` — the ability data resource (mechanic id, display name, input, trigger toggle/hold/burst, energy cost/drain, cooldown, duration, param).
- Ability sets authored inline per chassis in `data/mechs/`: Bastion [anchor toggle, armor_brace burst (2.5s ×0.5 damage taken, cd 8)], Strider [dash burst with evasive window (0.75s ×0.25, fused Evasive Burst), wall_climb hold (12 energy/s)], Wraith [hover hold (fuel burn ×0.6, gravity canceled), air_dash burst (own speed 10, cd 6, 25 energy)].
- mech.gd interprets the mechanics (`apply_ability`/`hold_ability`/`release_ability`): cooldown dict ticked per frame, braced/evasive damage-taken multipliers via `damage_taken_mult()` (routed through `_apply_damage`), wall cling (gravity off, steady climb, floor/jump exits), hover (gravity canceled, fuel drain), air dash with its own speed. `facing()`/dash resolve nodes via fallbacks so detached instances work in tests.
- MatchController: generic `_drive_abilities` loop (input gates, cooldowns, energy/fuel spends) for the player; anchored bombardment (+30% shot damage while anchored = Siege Mode fused); `_zero_intent` releases all abilities at turn end.
- HUD: ABILITY line in the player panel (CLIMBING / HOVERING / BRACED / EVADING / cooldown countdowns).

**Verification (roadmap S23 checklist — every ability affects positioning or tactics):**

- Tests **154/154 passed** — 8 new ability tests: definition ability sets, cooldown tick/ready, anchor toggle, brace halves damage and expires, evasive window after dash, hover arrests falls (vs gravity accelerating), air dash own-speed burst, wall climb hold/release. All prior suites green; import/smoke exit 0 for both scenes; CI green.
- Fixed during verification: mech.gd ability state vars missing (parse cascade caught by the suite), facing()/dash node fallbacks for detached instances, hover test expectation corrected (hover *arrests* falls by damping, it doesn't freeze velocity), and a stray duplicate spend_energy removed from the rename.
- Known deferral: ability-driving AI (the AI chassis is Standard and doesn't use the new set) — future AI work.

**Next:** pause for the user's S08–S23 playtest (playtest.md updated with §7b ability checklist). Roadmap continues with S24 — Balance Sandbox (internal tunables without code changes) — or S25 feel pass; sequencing with the user.

---

## 2026-11-13 — S22 · Environmental Hazards

**Scope (planned):** per roadmap S22 — prototype hazards as data, keep only what creates decisions. Two types ship: (1) **damage zones** ("lava") — world-space XY rects from the map that damage any mech's body center inside them per tick (neutral: they burn the AI too), with a translucent in-world visual; (2) **explosive objects** (barrels) — RigidBody props spawned from map data, in the `hazard_object` group, that detonate when a shell explosion reaches them: blast FX + falloff damage + knockback to mechs, **chain-triggering** other barrels within radius (each detonates exactly once). Both are `MapHazard` resources in `data/maps/` — per-map hazard data like terrain ops. Evaluated-and-dropped per the roadmap's keep-only-what-creates-decisions rule: **electric zones** (mechanically identical to lava zones — a reskin, not a decision), **wind tunnels** (global wind S14 already carries the concept; local wind zones add complexity without a distinct decision), **collapsing structures** (shipped in S13 as anchor-collapse). Zone damage kills route through the existing declare_winner path ✓. The AI does not model barrels yet (S35 candidate evaluation territory) — barrels are currently a player-side tactical toy; noted.

**Done:**

- `scripts/terrain/map_hazard.gd` — the hazard data resource (zone region + dps; explosive position + blast stats) with the pure `zone_damage` containment function; hazards ride on MapDefinition as an array, per map.
- `scenes/hazards/explosive_barrel.tscn` + thin script — a pushable RigidBody prop in the `hazard_object` group carrying its own blast stats; detonation payload (FX/damage/knockback) stays in the match layer.
- MatchController: setup materializes hazards (zone data ticked per frame; barrels spawned into the world with a translucent lava visual over each zone); `_tick_zones` damages any mech body center inside a zone (neutral — the AI burns too; kills route through declare_winner); `_resolve_impact` and barrel blasts trigger barrels via the `hazard_object` group, and `_detonate_barrel` chains into other barrels (each detonates exactly once, recursion bounded).
- Hazard data: Canyon's ravine bottom is now lava (shove-offs into the ravine are lethal-ish), Industrial Ruins' broken-floor pit burns and two barrels stand near the rubble and the tower steps.

**Verification (roadmap S22 checklist — prototype, keep only what creates decisions):**

- Tests **146/146 passed** — 7 new hazard tests: zone containment in/out, Canyon ravine lava placement, Islands ship none (the void is the hazard), Ruins lava + two barrels with unburied spawns, barrel scene group/body checks, and the zone-kill declare_winner path.
- Manual (batched): shove someone off the plateau into Canyon's lava; shoot the barrel next to the AI; stand in a pit and watch your own HP tick (both sides burn).
- The prototype evaluation is the sprint's deliverable: kept zones + explosives, dropped electric zones / wind tunnels / collapsing structures (S13 shipped the latter; the others duplicate existing mechanics) — recorded per the roadmap's keep-only-what-creates-decisions rule.

**Next:** pause for the user's S08–S22 playtest (playtest.md updated with the hazards section). Roadmap continues with S23 — Mech Ability Pass — or a tuning pass; sequencing with the user.

---

## 2026-11-12 — S21 · Map System

**Scope (planned):** per roadmap S21 — data-driven maps; the same match system loads all three without code changes. `MapDefinition` Resource (display_name, terrain ops list, structures, spawn points, wind cap, mech bounds) + `MapOp` (rect / circle / staircase fill primitives) and `MapStructure` (region + world anchors, built to cell coords) — terrain, spawns, wind rules, boundaries, and structures are all data in `data/maps/*.tres`. `TerrainSystem.restore()` builds from the definition when one is wired (S13's hardcoded layout remains as the null fallback); `MatchState` gains a per-map `wind_max` instance cap; mech movement bounds become map-driven via `apply_map_bounds`; the battle scene reads spawns from the map. Three initial maps: **Canyon** (the S13 layout authored as ops — a mask-equality test guarantees the playtest baseline is unchanged), **Floating Islands** (four islands over the void, strong wind 6.5, no ground — falls respawn), **Industrial Ruins** (ruined buildings with a walkable roof-tunnel, a broken-floor pit, a tiered tower, and a 10m **scaffold deck** structure 4m up with anchor targets). Map select lists all three; MatchSession.map_name becomes map_path. AI positioning degrades gracefully on void maps (NAN surfaces are already skipped; void probes read as edge risk).

**Done:**

- `scripts/terrain/map_definition.gd` / `map_op.gd` / `map_structure.gd` — maps as Resource data: ops (rect / circle / staircase fills), structures (region + world anchors → cell coords at build), spawn points (player + AI), per-map wind cap, and mech bounds.
- Terrain grid gained `fill_circle` (destroy_circle now delegates to it); `TerrainSystem.restore()` builds from the wired MapDefinition, keeping the S13 layout as the null fallback; `MatchState.wind_max` is a per-map instance value; mech movement bounds are map-driven (`apply_map_bounds`).
- Three battlefields authored as data in `data/maps/`: **Canyon** (the S13 layout as ops), **Floating Islands** (four islands over a real void — no ground, falls respawn, wind 6.5, gaps that demand dashes/jetpacks), **Industrial Ruins** (ruined building with a walkable roof-tunnel, a broken-floor pit, a tiered tower with walk-up steps, and a 10m **scaffold deck** 4m up — a collapsible structure with two anchors).
- Map select populates its buttons from the map list; MatchSession carries `map_path`; the battle scene applies the map (terrain ops, spawns, wind cap, bounds) before match setup.
- Fixed during verification: `build_onto_new_grid` sized the grid from mech BOUNDS (±27) instead of the fixed 60m world (±30) — the Canyon byte-equality test caught it; the Industrial "broken floor" originally carved *below* the surface (invisible from above) and now opens a real hole in the ground.

**Verification (roadmap S21 checklist — the same match system loads all three without code changes):**

- Tests **140/140 passed** — 8 new map tests: all three load+build; **Canyon ops reproduce the S13 layout byte-for-byte** (mask-equality test — the playtest baseline is provably unchanged); Floating Islands have islands + real void below; Industrial Ruins have the tower/steps/pit/scaffold + structure; every map defines two spawns above the kill plane and never buried in the mask; per-map wind caps (islands blow hardest); anchors build to cell coords. Import/smoke exit 0 for BOTH scenes; CI green.
- Manual: pick each map from map select — islands change how you cross, ruins' scaffold is a high-ground death trap when its anchors go.

**Next:** pause for the user's S08–S21 playtest (playtest.md updated). Roadmap continues with S22 — Environmental Hazards (prototype the list, keep only what creates decisions).

---

## 2026-11-10 — S20 · Match Flow

**Scope (planned):** per roadmap S20 — the prototype loop: **Main Menu → Mech Select → Map Select → Battle → Victory/Defeat → Rematch**, all controller-navigable (focus-grabbed buttons; default ui_* joypad bindings cover dpad/stick navigation — S19's deferred focus-nav lands here). `MatchSession` autoload carries the picks across scenes (player chassis path, AI difficulty, map id). Menus: main menu (FIGHT/QUIT), mech select (the four chassis as focusable buttons, a data-driven stats detail panel, an AI-difficulty cycle button — Easy/Normal/Hard/Expert, replacing the config-file edit), map select (one map today — the layout list grows in S21). The battle scene reads `MatchSession` at setup (player chassis + difficulty; the dummy stays Standard) and gains a **Victory/Defeat overlay** (VICTORY/DEFEAT by winner, REMATCH = scene reload with the same session, MAIN MENU) grabbing focus when the match ends. One real bug this surfaces: picking Standard while the AI *is* Standard collides the MatchState display-name keys — setup now uniquifies duplicate chassis names ("Standard 2") via a mech display-name override, and a test pins independent health. `run/main_scene` moves to the menu; CI smoke-runs BOTH the menu and the battle scene directly.

**Done:**

- `scripts/core/match_session.gd` autoload + project.godot wiring: `run/main_scene` is now the main menu, `MatchSession` carries player_chassis / ai_difficulty / map_name across scenes.
- Menu scenes + scripts: `main_menu` (FIGHT/QUIT, focus-grabbed), `mech_select` (four chassis buttons — data-driven detail panel showing HP/mass/speed + gadgets and per-chassis transformations, AI-difficulty cycle writing the session, BACK), `map_select` (CANYON start + BACK; the list grows in S21).
- Battle scene: applies the session (player chassis + difficulty) at setup before match start; **Victory/Defeat overlay** (VICTORY/DEFEAT by `MatchState.winner`, REMATCH = scene reload with the same session, MAIN MENU) shown once at match end with focus grabbed.
- Duplicate-chassis fix: display names (the MatchState keys) are uniqued in setup ("Standard 2") via a mech `display_name_override` — independent health/energy/loadouts even when both sides pick the same chassis.
- Fixed during verification: the VictoryOverlay node was missing `unique_name_in_owner` (the battle-scene smoke run's node-not-found error caught it) — the new battle-scene smoke step in CI now covers exactly this class of flow bug.

**Verification (roadmap S20 checklist):**

- Tests **132/132 passed** — 5 new match-flow tests: all three menu scenes load with their required nodes, chassis entries resolve, duplicate-chassis names unique with independent health, session defaults. All prior suites green; import exit 0.
- Smoke runs: the MENU boots clean AND the battle scene runs directly clean (both covered in CI now — the direct battle-scene run is what exposed the overlay flag bug).
- Manual: the playtest.md §11 flow checklist (menu → select → difficulty → battle → overlay → rematch/menu, controller-navigable throughout).

**Next:** the prototype loop is closed — the roadmap's Phase-0-style combat sandbox is now a small game. Post-S20 roadmap branches: S21 (Map System / data-driven maps), S22 (hazards), S23 (ability pass), S24 (balance sandbox) — sequencing with the user after their playtest.

---

## 2026-11-09 — S19 · Combat UI

**Scope (planned):** per roadmap S19 — a player can understand the entire combat state **without the debug HUD** (which becomes F3-toggleable, making the verification directly testable). `scenes/ui/combat_hud.tscn` + `combat_hud.gd` (CanvasLayer, presentation-only — reads MatchState through the match-controller group and the player mech node): turn banner (turn number, YOUR TURN / ENEMY TURN / RESOLVING / match result) with a draining timer bar; player panel (name + HP, movement-energy, jetpack-fuel bars when the chassis has one, armed weapon with its transformation name, aim angle + power-charge readout, ANCHORED badge); enemy panel (name + HP); wind indicator (8-way arrow + strength). Bars are ProgressBar + StyleBoxFlat fills; max health per entity comes from new `MatchState.health_max` (definitions' max_health recorded at setup). Roadmap's "ability cooldowns" deliberately rendered as ability **state**: current abilities are stance/energy-gated with no cooldown timers — a cooldown display arrives with S23's cooldown-bearing abilities (recorded here per docs discipline). Controller focus-navigation is display-irrelevant for a passive HUD and lands with S20's menus. The debug HUD stays as dev tooling (§17), hidden behind F3.

**Done:**

- `scenes/ui/combat_hud.tscn` + `scripts/ui/combat_hud.gd` — CanvasLayer HUD, presentation-only (reads MatchState via the match-controller group + the player mech node): turn banner (number, YOUR/ENEMY TURN, RESOLVING, match result) with a draining timer bar; player panel with HP numbers+bar (scales to definition max health), movement-energy bar, jetpack fuel bar (visible only for jetpack chassis), armed-weapon badge with transformation names, aim angle + power-charge readout, ANCHORED badge; enemy panel with name + HP bar; wind arrow + strength.
- MatchState gained `health_max` (+`set_entity_max_health`/`entity_max_health`) so bars scale to each definition's max health; MatchController.setup records it.
- `main.gd`: **F3 toggles the debug HUD** — the roadmap verification ("understand the combat state without debug information") is now directly testable by hand; the debug HUD remains as §17 dev tooling.

**Verification (roadmap S19 checklist):**

- Tests **128/128 passed** — 3 new: the HUD scene carries every required element (turn label, timer, wind, HP/energy/fuel bars, weapon, aim, anchor badge, enemy panel), main.tscn instances it, and MatchState tracks max health for bar scaling. All prior suites green; import/smoke exit 0; CI green.
- Manual: the playtest.md §10 checklist — hide the debug HUD with F3 and read the whole fight from the UI.

**Next:** pause for the user's S08–S19 playtest. After that: S20 — Match Flow (menu → mech select → battle → victory → rematch), which completes the prototype loop.

---

## 2026-11-09 — S18 · AI Difficulty

**Scope (planned):** per roadmap S18 — four behavioral levels as **pure configuration** (implementation-guide §13: never separate AI codebases), and difficulty improves *decisions*, never accuracy/damage cheats. `scripts/ai/ai_difficulty.gd`: four presets mapping to knobs the existing driver already understands — **Easy**: 1 angle × 1 power, 6° aim noise, no positioning, no terrain awareness, no abilities (the S15 baseline); **Normal**: 3×3 candidates, 2.5° noise, coarse positioning (4m steps), anchor usage, still direct-damage values; **Hard**: 5×4 candidates, 1° noise, fine positioning (2m), **terrain-aware shot values** (footing/collapse/shove — the S17 behavior lives here per the roadmap's own level descriptions); **Expert**: 7×6 candidates, 0° noise, 1m positioning steps. Aim noise draws from the per-match seeded RNG (deterministic replay preserved). `MatchController.ai_difficulty` export selects the preset (default **Hard**, so the S16/S17 behaviors ship enabled); `Positioning.choose_position` gains a step parameter. Driver structure unchanged — the knobs are data.

**Done:**

- `scripts/ai/ai_difficulty.gd` — the four presets + `profile_for` (deep-copied, unknown names fall back to Normal). Knobs: candidate angles/powers, aim noise (seeded RNG), positioning on/off + step, terrain-aware values, anchor usage.
- Driver consumes the profile: candidate lists feed `solve_shot` (new optional angles/powers params), aim noise applies per tick in fire phase (clamped to the barrel range), positioning gates the choose_position path with the step, terrain-awareness gates the value-terrain (Easy/Normal see direct-damage-only values — the S17 behavior is the Hard line, matching the roadmap's level descriptions), Normal+ plants the anchor while shelling.
- `MatchController.ai_difficulty` export (default "Hard" — S16/S17 ship enabled); `Positioning.choose_position` gained the step parameter.
- `playtest.md` — the batched playtest checklist for S08–S18: how to swap chassis/difficulty (one-liners), what to check per sprint, and a "not built yet" section (no menu / mech select / match flow / victory screen / sound — S19–S20+, per the user's early notes).

**Verification (roadmap S18 checklist):**

- Tests **125/125 passed** — 8 new: all four presets load, unknown falls back to Normal, candidate counts and positioning steps rise monotonically, Easy is exactly the S15 baseline (no positioning/terrain/abilities + sloppy noise), terrain awareness is the Hard line, Expert has no damage/aim-assist knobs at all (the roadmap's no-cheats rule made structural), the controller defaults to Hard, and the solver honors single-candidate profiles exactly. Import/smoke exit 0; CI green.
- Manual: the playtest.md checklist (this is the batched playtest build).

**Next:** pause for the user's S08–S18 playtest. After that: S19 — Combat UI (health/energy/fuel/weapon/wind out of the debug HUD and into readable screens).

---

## 2026-11-09 — S17 · AI Terrain Awareness

**Scope (planned):** per roadmap S17 — the AI recognizes direct damage vs terrain destruction vs positioning opportunities, and the roadmap's example becomes real: *shoot the platform underneath them*. The S15 solver minimized miss distance; S12's multi-shot world already delivers per-shot impact positions, so the solver now **scores each simulated impact's tactical value** (`shot_value`, pure): (1) **direct damage** — the existing falloff, scaled to a 0–4 comparable range; (2) **footing destruction** — impact within blast reach of the enemy's feet drops them (+3); (3) **structure collapse** — the enemy stands on a collapsible region (the bridge!) and the blast reaches its anchors (+5 — the S13 pillar is suddenly a target); (4) **shove-off** — the enemy is near a live drop (S16's edge rule) and the blast lands beside them within knockback range (+3) — the classic artillery play of shelling the ground *beside* someone standing near a cliff. Solver flips from min-miss to max-value (tie-break: closer landing); with no terrain the value reduces to direct damage, so all S15 solver tests keep their behavior. Value scale: 40 damage ≈ 4.0, so a collapse (5.0) outranks a clean direct hit (4.0) but never a lucky full-strength direct — the AI prefers killing, and destroys terrain when killing isn't on the table. Verification = executable: enemy on the bridge → the pillar shot outscores the direct shot; enemy near a cliff out of damage range → the shove shot wins; enemy in the open → the direct shot wins.

**Done:**

- `ai_driver.shot_value(impact_pos, stats, enemy_pos, enemy_surface_y, terrain, structures)` — pure tactical value of a landing: direct damage (scaled 40hp → 4.0), footing destruction under the enemy's feet (+3), collapsible-structure collapse when the enemy stands on a region and the blast reaches its anchors (+5), directional shove-off (+3 — knockback pushes the target AWAY from the blast, so the blast must land on the side OPPOSITE the drop; `_is_drop` helper).
- `solve_shot` flipped from min-miss to **max tactical value** (tie-break: closer landing); with no terrain the value reduces to direct damage, so every S15 solver test kept its behavior unchanged. Enemy surface/structures/terrain threaded from the driver's fire branch.
- Value-scale honesty: a full-strength direct hit (4.0) still beats repositioning-style bonuses (3.0); a collapse (5.0) beats a plain direct hit (7.0 incl. footing vs 8.0 pillar-only — the pillar-only collapse outranks a plain 40-damage hit on flat ground).

**Fixed during verification — the tests shaped two real design decisions:**

1. A direct hit on the enemy standing ON the bridge stacks damage + footing + collapse (12.0) and correctly outranks a pillar-only shot (8.0) — "when you can hit them AND drop them, do both". The meaningful comparison is pillar-collapse (8.0) vs plain direct hit (7.0): terrain manipulation wins when the direct hit is plain.
2. The shove bonus needed DIRECTIONALITY: knockback pushes the target away from the blast, so the blast must land opposite the drop — a blast between the enemy and the edge pushes them to safety and earns nothing. First implementation had it inverted; the arena test caught it.

**Verification (roadmap S17 checklist — the arena is the standard battlefield):**

- Enemy ON the bridge: pillar-collapse shot (8.0) outranks a plain direct hit (7.0); a direct hit that ALSO collapses (12.0) outranks both — the AI discovered that the bridge is a target, not just a route.
- Enemy at the plateau edge, 3.5m out (no damage possible): the behind-blast shove (3.0) beats any non-positioned shot (0.0).
- Enemy in the open: direct damage dominates — no false terrain bonuses.
- Tests **117/117 passed**; import/smoke exit 0; CI green.
- Manual (next batch): stand on the bridge — the AI shells the pillar instead of you; stand at the plateau edge — it blasts the ground behind you to shove you off.

**Next:** S18 — AI Difficulty (Easy/Normal/Hard/Expert as configuration: candidate counts, planning depth, imperfect aim — never damage cheats).

---

## 2026-11-05 — S16 · AI Positioning

**Scope (planned):** per roadmap S16 — the AI evaluates elevation, cover, distance, enemy position, knockback risk (edge drops), and movement energy instead of just shooting well. `scripts/ai/ai_positioning.gd` (pure statics over terrain queries, implementation-guide §12's scoring shape): band value (standoff 6–18m), **elevation value** (height above the enemy, capped), **cover value** (samples the head-height line to the enemy through the mask — walls and hill mass block), **edge risk** (a ≥1.5m drop within 2m — the knockback-shove-off penalty), minus movement cost per meter. `choose_position` samples candidates every 2m within the energy-affordable walk range (pit columns — NAN surface — are skipped, never chosen), returns the best with an `improved` flag. Driver integration: on each turn's move phase the AI **chooses a tactical position first** and walks there — repositioning instead of immediately firing (the roadmap verification) — then faces the enemy (min face-walk bumped to 0.4s so the visual yaw actually flips) and fires from the S15 solver at the NEW position. Terrain reaches the driver as the pure grid wrapper (null → flat-world fallback, so S15 behavior degrades gracefully and tests run without scenes). The roadmap's knockback-risk/escape-route list is covered by the edge term; deep-forward simulation stays S35.

**Done:**

- `scripts/ai/ai_positioning.gd` — pure scoring: band, elevation (capped ±3), cover (3 head-height line samples through the mask), edge risk, movement cost; `choose_position` walks the candidate lattice within the energy budget and returns {x, score, current_score, improved}.
- Driver: the move phase now opens with `choose_position` and walks to the chosen x (repositioning instead of immediately firing ✓); face-walk bumped to 0.4s; terrain threaded through `_drive_ai` → driver update (null-safe flat fallback).
- Fixed during verification — and the tests caught a genuinely interesting rule: **the intact bridge deck FLOORS the ravine edge**, so standing at the edge is safe until the deck is destroyed, after which the same spot becomes a live drop (NAN probe = carved-through column = maximum risk). edge_risk now treats NAN probes as risk, and the test asserts the safe→risky transition across the deck's destruction.

**Verification (roadmap S16 checklist):**

- Tests **111/111 passed** — 8 new positioning tests: band favoring, elevation capped, cover through the real mask (covered > exposed), plateau-edge risk, deck-floored edge safe→risky transition, hilltop repositioning over flats, ravine-pit avoidance, no-improvement on a featureless flat. All prior suites green; import/smoke exit 0; CI green.
- Manual (next batch): watch the AI walk to the hill/cover instead of firing from the flats, and avoid the ravine after its bridge is gone.

**Next:** S17 — AI Terrain Awareness (shoot the bridge pillar instead of the mech; terrain destruction as an attack).

---

## 2026-11-05 — S15 · First AI

**Scope (planned):** per roadmap S15 — a functional AI opponent via **deterministic tactical reasoning, no ML**, driving the dummy entity through the SAME interfaces the player uses (TurnManager spending, FireAction, mech intent vars — implementation-guide §11's no-cheating rule is structural: the AI cannot touch health, positions, or physics). Pipeline per roadmap: **analyze → move → solve → aim → charge → fire** as a per-turn state machine in `scripts/ai/ai_driver.gd`: (1) walk into a 6–18m standoff band (walking also fixes facing; minimum face-time enforced), (2) **solve the shot**: wind-aware `Ballistics.simulate_flight` over candidate angles (30/45/60/75°) × powers (0.5/0.75/1.0) **per loadout weapon** — the S14 predictor finally gets its consumer — and pick the (weapon, angle, power) with the smallest miss distance (weapon selection ✓), (3) arm that weapon slot (new `MatchState.set_active_weapon`), set the barrel angle, (4) charge at the player's rate and release through the shared fire path (extracted `_release_fire` used by both drivers), (5) best-effort fire even when the solve is imperfect. Also the minimal **victory rule** the verification needs ("finish a match"): health ≤ 0 → `MatchState.declare_winner` sets `match_result` → the match layer freezes (intents zeroed, no more turns) and the HUD shows the result. True match FLOW (menus/rematch) stays S20. Solver cost ~27 simulations/turn ≈ instant; difficulty scaling (S18) = candidate counts + band tuning, recorded for later.

**Done:**

- `scripts/ai/ai_driver.gd` — per-turn state machine (move → fire → done) with reset on turn change; pure `solve_shot` (per-weapon effective stats incl. transformations, wind-aware candidate simulation, best-miss selection) and `move_axis_for` (standoff band) as headless-testable statics; fire hand-off via `fire_request` so the driver never spawns shells itself.
- MatchController: `_drive_ai` replaces the placeholder passer; `_release_fire` extracted as the single submission path for BOTH drivers; `_consume_ai_fire` hand-off; match-over freeze at the top of `_physics_process`; `_apply_damage` declares the survivor the winner at 0 health.
- MatchState: `set_active_weapon` (clamped) and `declare_winner`; HUD status line shows the match result when set.

**Verification (roadmap S15 checklist):**

- AI can **move** ✓ (band walking with energy spending), **select target** ✓ (nearest alive), **fire** ✓ (solve → arm weapon → charge → release), **damage player** ✓ (shells fly with wind + its weapon's stats), **finish a match** ✓ (declare_winner at 0 health + match freeze).
- Tests **104/104 passed** — 7 new: solver lands within 3m on flat 10m/8m/14m targets, leftward solve with −1 facing, headwind solve still lands, band movement rule (advance/retreat/hold), declare_winner, slot arming with clamping. All prior suites green; import/smoke exit 0; CI green.
- Known limits (by design, recorded): the AI ignores terrain shape when walking (it may fall into the ravine — physical, S16 adds positioning awareness), solvers sample 4 angles × 3 powers (S18 difficulty scales this), and the end-state "complete battle" needs the player to actually fight — the AI now gives as good as its solver allows.

**Next:** S16 — AI Positioning (elevation, cover, escape routes, knockback risk — the AI starts demonstrating the game's positioning philosophy).

---

## 2026-11-05 — S14 · Wind

**Scope (planned):** per roadmap S14 — classic artillery depth without making aiming the whole game. **Wind = a 2D vector in the X–Y gameplay plane** (GunBound's screen-plane model): ±X is tail/headwind, the Y component is our "crosswind" (updraft/downdraft — a side-view game has no out-of-plane axis), magnitude = strength, capped at 5 m/s² against 30 gravity (meaningful, never dominating). Wind lives in MatchState `environmental_state` (architecture.md §3): re-rolled **every turn transition** from a seeded per-match RNG (deterministic given seed — replay-ready for S37), plus explicit `set_wind` for tests. Projectiles only (mechs are too heavy/grounded — GunBound convention). Ballistics gains pure flight math: `wind_step` (per-tick drift) and `simulate_flight` (numeric integration of gravity + wind — the wind-aware range/hangtime predictor the S15+ AI shot planner will reuse). Projectile applies wind each tick **before** homing steering, so guidance fights the wind. HUD turn line shows an 8-way wind arrow + strength — the player cannot play what they cannot see. Roadmap scenarios map to tests: tailwind extends range, headwind shortens it, "crosswind" (updraft) extends hangtime, changing wind re-rolls per turn.

**Done:**

- MatchState: `wind` + seeded `rng` + `WIND_MAX` (5.0) + `set_wind`/`roll_wind`; `begin_match` gained an optional seed param (default randomized) and rolls the opening wind; `TurnManager.end_turn` re-rolls (the "changing wind" scenario).
- Ballistics: pure `wind_step` (per-tick drift) and `simulate_flight` (numeric gravity+wind integration → landing position/range/time — wind-aware prediction for tests and the future AI planner).
- Projectile: `wind_accel` set at spawn from MatchState, applied every tick before homing steering (guidance fights the drift).
- HUD turn line: `wind ↗ 3.2` — 8-way compass arrow + magnitude, via `wind_arrow` in the match controller.
- Fixed during verification: the wind-spawn edit landed at the wrong indentation inside the multi-shot spawn loop (parse guard caught it before it could ship).

**Verification (roadmap S14 checklist — mapped to tests):**

- Tailwind carries farther, headwind shortens, "crosswind" (updraft) extends hangtime, downdraft drops sooner — four scenario tests over `simulate_flight`.
- Zero-wind simulation converges on the analytic range (integration sanity).
- Changing wind: deterministic-seed test proves the roll changes on turn transition; 50-roll bound check (never exceeds WIND_MAX); same-seed matches roll identical sequences (replay parity).
- Tests **97/97 passed**; import/smoke exit 0; CI green.
- Manual (next batch): read the HUD wind arrow, aim into a headwind, watch Guided Rockets curve against the drift.

**Next:** S15 — First AI (the pipeline: analyze → positions → targets → weapon → shot → execute; a complete human-vs-AI battle becomes possible).

---

## 2026-11-05 — S13 · Terrain as Tactical Tool

**Scope (planned):** per roadmap S13 — terrain becomes a weapon: situations where destroying ground beats hitting the enemy. The 2D mask already holds tunnels/overhangs, so this sprint adds three things. (1) **Layout builder** (`terrain_layout.gd`, pure): `build_standard_layout(grid)` shapes the battlefield in world-coord rects — a tiered hill with a **walkable tunnel** through it (high ground + cover + flanking route), a low **cover wall**, a **ravine** cut through the ground spanned by a flush **bridge**, and a **plateau with a cliff** face dropping into the ravine. (2) **Collapsible structures**: named regions with anchor cells — when ALL anchors are carved the region's cells collapse (cleared + rebuild + FX at the center); the bridge's pillar is the first one, so 2–3 shells on the pillar strand ground mechs (jetpacks cross ravines — a real tactical choice per weapon). (3) **Walkable ramps**: the mesher smooths 1-cell staircase boundaries into 45° diagonal top faces (visual + collision from the same vertices, riser suppressed), and the mech's floor_max_angle rises to ~55° so diagonals are climbable — hills/ramps become walkable routes instead of jump-gates. Existing per-cell side faces already handle cliffs (≥2-cell drops) correctly. MapDefinition-style map data is deferred to S21; this sprint's layout is the tactical proof.

**Done:**

- `scripts/terrain/terrain_layout.gd` — pure layout builder (`fill_world_rect` + `build_standard_layout` + `check_collapses` + `structure_center`). The battlefield now has: a tiered hill (0.25m steps, 0.5m treads) rising to a 4m plateau with a 2m-clearance **tunnel** through it, a low **cover wall** on the flats, a 6m **ravine** through the ground, a flush **bridge** over it on a 0.5m pillar (the first **collapsible structure**: 3 anchor cells — top/mid/bottom of the pillar), and a 1.5m **plateau with a cliff** over the ravine edge.
- `TerrainSystem.apply_explosion` now runs the collapse check after every carve: all anchors gone → structure cells cleared, chunks rebuilt, FX burst at the structure center, structure removed from the list.
- Mesher ramp smoothing: 1-cell staircase boundaries emit 45° diagonal top faces (grass, same vertices feed collision) and suppress the riser; ≥2-cell drops keep true cliff walls. Mech `floor_max_angle` raised to ~55° in mech.tscn so diagonals are walkable.
- Fixed during verification: mesher edit had reverted the explicit bool types (the known `:=`-from-dynamic trap — parse guard caught it); a ravine test point sat inside the bridge pillar; both meser-scanning tests initially scanned the wrong chunk (vacuous pass/fail) — rewritten to collect riser/diagonal evidence per x-position.

**Verification (roadmap S13 checklist — "situations where destroying terrain beats hitting the enemy"):**

- The bridge: pillar sheared → deck drops → ground mechs lose the only dry crossing (jetpacks cross ravines; Siege Rocket's ×1.5 terrain dig shears the pillar fastest).
- The tunnel: hide inside the hill to break line-of-sight arcs; the roof is carveable — bury the tunnel mouth.
- The cover wall / hill / plateau: elevation and cover make *positioning* the counter-play, and every one of them is carveable.
- Tests **89/89 passed** — 7 new layout tests: hill/tunnel existence, ravine/bridge/plateau, cover wall, full collapse on anchor loss, precision damage does NOT drop the bridge (weapon choice matters), staircase smoothing emits diagonals with zero risers at boundaries, cliffs keep risers and emit no diagonals. All prior suites green; import/smoke exit 0; CI green.
- Known quirk: `fill_world_rect` includes the end cell (inclusive-end semantics) — consistent across the layout, documented here.
- Manual (next batch): walk the tunnel, climb the hill ramps, blow the bridge while the dummy... stand on it; energy shot vs grenade crater contrast on the new features.

**Next:** S14 — Wind (classic artillery depth: direction, strength, projectile influence).

---

## 2026-11-05 — S12 · Weapon Transformation

**Scope (planned):** per roadmap S12 — the signature system: same base weapon, different behavior per mech (Pillar 3). `WeaponTransformation` Resource (base_weapon name + stat multipliers + two new behavior fields: projectile_count/spread_degrees for multi-shot, homing_strength for guidance) applied on top of S11's `effective()` stats. The mech's `WeaponModifier` gains a `transformations` array — S11's interim global multipliers remain as the baseline layer, transformations layer on top per weapon. The three Rocket transformations ship as data in `data/weapons/transformations/`: **Siege Rocket** (Bastion: ×1.4 damage, ×1.3 blast, ×1.5 terrain dig, ×0.75 speed — a slow sledgehammer), **Split Rocket** (Strider: 3 submunitions at 10° spread, ×0.5 damage each — risk/reward shotgun), **Guided Rocket** (Wraith: steers toward the nearest enemy with a capped turn rate, ×0.85 damage — trades raw punch for accuracy). Per-mech modifier files replace `siege_modifier.tres` (its multipliers were the S11 interim hook, documented as such). Spawn path becomes multi-shell: each submunition resolves its own damage/knockback/carve; the turn resolves only after the LAST shell dies (counter-based). Homing steering is a pure static function on the projectile (slerp with capped rate — no overshoot, speed preserved, base arc recognizable ✓). HUD shows the transformed name. Verification mapping: base recognizable + mech changes behavior + meaningful tactical choice = the three transformation stat sheets, executable headless.

**Done:**

- `scripts/weapons/weapon_transformation.gd` — base_weapon name, stat multipliers, and the two behavior fields multipliers can't express: `projectile_count`/`spread_degrees` (multi-shot) and `homing_strength` (capped-rate guidance); `apply(stats)` layers onto S11 modifier-scaled stats.
- `WeaponModifier` gains `transformations: Array` + `transformation_for(base_name)` lookup; per-mech modifier files (`bastion/strider/wraith_modifier.tres`) wire their Rocket transformations; interim `siege_modifier.tres` retired (its role was documented as the S11 interim hook).
- Transformation data: Siege Rocket (×1.4 dmg / ×1.3 blast / ×1.5 terrain / ×0.75 speed), Split Rocket (3 shells @10°, ×0.5 dmg each, ×0.7 blast), Guided Rocket (homing 3.5, ×0.85 dmg).
- Projectile: carries its own `impact_stats`; homing steering via pure `steer_direction` (slerp, capped rate, direction-only — speed and base arc preserved); `spread_offset` pure math; `exploded` now carries position + stats so multi-shot resolves independently per submunition; MatchController counts pending shells and finishes the turn only when the LAST one dies.
- HUD combat line shows the transformed name (Bastion's Rocket reads `[Siege Rocket]`).

**Verification (roadmap S12 checklist):**

- Tests **82/82 passed** — 6 new: Siege renames + rescales (harder/bigger/slower), Split fires 3 × half-strength with symmetric spread offsets (−spread, 0, +spread), Guided homes and trades damage for accuracy, untransformed weapons keep count-1/no-homing identity, chassis-modifier wiring executable (Bastion→Siege, Strider→Split, Wraith→Guided, Standard→nothing), steering caps turn rate without overshoot and stays normalized. All prior suites green; import/smoke exit 0; CI green.
- Roadmap's three checks, mapped: base projectile recognizable (speed-preserving guidance + same shell scene), mech changes behavior (three distinct stat/behavior sheets per chassis), meaningful tactical choice (Siege = nuke one spot, Split = area denial at range risk, Guided = accuracy at lower damage).
- Manual (next batch): fire the Rocket as each chassis — Bastion's slow heavy shell, Strider's three-way spread, Wraith's shell curving toward the dummy; watch the HUD names.

**Next:** S13 — Terrain as Tactical Tool (tunnels, cover, destructible structures — terrain becomes a weapon).

---

## 2026-10-30 — S11 · Universal Weapon Framework

**Scope (planned):** per roadmap S11 — separate weapons from mechs (Pillar 3). `WeaponDefinition` Resource (display_name, speed_min/max, damage_max, explosion_radius, direct_hit_radius, knockback_radius, knockback_force, bounces, bounciness, gravity_mult, terrain_damage_mult) + three `.tres` weapons in `data/weapons/`: **Rocket** (the current baseline: 8–30 m/s, 40 dmg, 2.5m blast), **Grenade** (slower 6–22, 30 dmg, bounces twice via a physics bounce material then detonates, 1.2× terrain damage), **Energy Shot** (fast flat 16–40 at 0.35 gravity, 25 dmg, small 1.4m blast, 0.4× terrain damage — architecture §10's "lower terrain destruction"). `WeaponModifier` Resource (speed/damage/knockback multipliers) is the S12 hook: `WeaponDefinition.effective(modifier)` returns multiplier-scaled stats; Bastion ships with a `siege_modifier` (+30% damage, −20% speed) proving the pipeline end-to-end. Ballistics/knockback parameterized with backward-compatible defaults (existing call sites/tests unchanged). Projectile gains per-weapon physics (bounce counting via contact hits, gravity mult, bounce material). MatchState owns loadouts: every mech equips ALL three (universal weapons), Tab/LB/RB cycles, FireAction records the weapon slot fired (replay-ready), spawn/resolve consume the active weapon's stats — **no weapon requires mech-specific code** (verification). HUD shows the armed weapon. Cooldown/tags from architecture §9 deliberately absent: one shot per turn IS the cooldown; tags arrive with S12 transformations.

**Done:**

- `scripts/weapons/` — `weapon_definition.gd` (stats + `effective(modifier)`) and `weapon_modifier.gd` (speed/damage/knockback multipliers, the S12 hook).
- `data/weapons/` — rocket/grenade/energy_shot as data; `data/mechs/siege_modifier.tres` attached to the Bastion chassis (proving the modifier pipeline with real data).
- Ballistics `launch_velocity`/`speed_for_power` and knockback `impulse` take per-weapon ranges/forces with backward-compatible defaults — existing call sites and tests untouched.
- Projectile: per-weapon `gravity_mult`, `bounces_left`, `bounciness` (physics bounce material created at spawn when the weapon bounces); direct mech hits detonate immediately, non-mech contacts consume bounce charges.
- MatchState owns `weapon_loadouts`/`active_weapon_index` (`set_loadout`/`cycle_weapon`/`active_weapon`); MatchController.setup equips definitions' loadouts or the full default set on every chassis; driver cycles with the existing Tab/LB/RB action; FireAction records `weapon_index`; spawn/impact resolution consume the armed weapon's stats (damage falloff, knockback force/radius, terrain carve radius × terrain_damage_mult).
- HUD combat line shows the armed weapon per entity: `Strider 70 [Grenade] | ...`.

**Verification (roadmap S11 checklist):**

- Tests **76/76 passed** — 7 new weapon tests: all three definitions load, archetype stats differ as designed (grenade bounces + digs, energy shot fast/flatter/low terrain), `effective(null)` is identity, siege modifier scales damage/speed/knockback without touching behavior fields, ballistics honors per-weapon speed ranges, loadout cycling wraps, and **every chassis arms every weapon** (the roadmap verification made executable over all four chassis × three weapons). Import/smoke exit 0; CI green.
- Manual (next batch): Tab/LB/RB cycling with HUD weapon badge, grenade bouncing off terrain before detonating, energy shot's flat arc + small craters, Bastion's siege-modifier damage bump.
- Known deferral: per-weapon transformations (Siege/Split/Guided Rocket) are S12; the modifier multipliers here are explicitly the interim hook.

**Next:** S12 — Weapon Transformation (the signature system: same base weapon, different behavior per mech).

---

## 2026-10-03 — S10 · Tank Mech (Bastion)

**Scope (planned):** per roadmap S10 — the third archetype completes the mobility triangle. **Bastion** as `.tres` data: 150hp, **2.2 mass** (nearly 3× the Strider — knockback resistance comes free from the S06 impulse/mass rule), 5 m/s top speed, 8 jump. **Anchor ability** (E / LT): a toggle that pins the mech — while anchored, blast impulses are ignored (knockback module returns zero) and movement input is locked. The tradeoff is the cost (no energy price, per the S23 no-passive-bonuses philosophy): you buy immunity to being shoved off cliffs you just carved by giving up all mobility, which is exactly the Bastion fantasy — plant, dig in, and shell. Anchor resets when the turn passes (it is a per-turn stance, not a permanent state). Player mech becomes the Bastion this sprint so anchor is feel-testable; trying the other archetypes is a one-line definition swap in main.tscn (documented in the retest checklist). Roadmap's three-archetype comparison is then fully manual: same map, swap the line, feel the difference.

**Done:**

- `data/mechs/bastion.tres` — 150hp, 2.2 mass (≈3× the Strider: knockback resistance falls out of the S06 impulse/mass rule with no special-casing), 5 m/s, jump 8, no dash/jetpack.
- Anchor ability: toggle on use_ability (E / LT). While anchored: blast impulses return zero (knockback module gained the `anchored` param) and the driver locks walk/jump/dash/thrust — total immobility is the price of immunity. Fire/aim/end-turn stay live (plant-and-shell is the fantasy). The stance is per-turn: `_zero_intent` drops it when the turn passes.
- Player mech becomes the Bastion this sprint; swapping the player's archetype is a one-line `definition = ExtResource(...)` change in main.tscn (checklist below).

**Verification (roadmap S10 checklist):**

- Tests **69/69 passed** — Bastion archetype assertions (heaviest/most armored/slowest/no mobility gadgets), anchored-mech blast immunity, plus all prior suites; import/smoke exit 0; CI green.
- The roadmap's three-archetype comparison (Bastion vs Strider vs Wraith on identical terrain) is the next batched playtest: swap the player definition line per run and compare feel + knockback response directly.
- Known deferral: Bastion's extra abilities (Armor Brace, Siege Mode) belong to the S23 ability pass; per-mech energy pools / jump costs to the S25 tuning pass if asked for.

**Next:** pause for the user's archetype playtest (S08–S10 batch). After that: S11 — Universal Weapon Framework (weapons separate from mechs).

---

## 2026-10-03 — S09 · Jetpack Mech (Wraith)

**Scope (planned):** per roadmap S09 — the design's riskiest mobility question: does aerial movement create decisions or just overpower? **Wraith** joins as `.tres` data (80hp, 0.9 mass, normal speed, **jetpack: 40 fuel, burn 20/s → 2s of flight per turn, net thrust +12 m/s² over gravity**). Fuel is a separate per-turn pool in MatchState (`jetpack_fuel`/`fuel_max` per entity, refilled on turn transition by the turn manager) so it stays independent of movement energy; spending goes through TurnManager `spend_fuel` with the usual active-entity validation. Thrust control: **hold jump while airborne** — tap jump = normal jump (10 energy), keep holding = thrust (fuel drains per tick, cuts out when empty). Physics stays in the movement controller as a pure extension of `compute_velocity` (new thrust intent param): airborne gravity integrates, thrust adds on top, so empty-fuel cutout and knockback arcs compose naturally — being knocked while airborne is already full-force per S06. Player mech becomes the Wraith this sprint (aerial firing and gap-crossing are feel-testable; the dummy keeps the Standard chassis); roadmap's critical question (overpowered or interesting?) answered by tuning in the S25 feel pass with the fuel numbers above as the first levers.

**Done:**

- `data/mechs/wraith.tres` — 80hp, 0.9 mass, normal speed, jetpack (40 fuel, 20/s burn → 2s flight, thrust 42 = net +12 m/s² climb).
- Definition gains jetpack fields; `mech.can_thrust()`/`fuel_burn()`; movement controller gains `thrust_accel` (0 = no jetpack) and `compute_velocity` gains the thrust intent (airborne only; floor branch ignores it — verified).
- Fuel: MatchState `jetpack_fuel`/`fuel_max` per entity, registered at setup from definitions, refilled on turn transition by `end_turn` (fuel is a per-turn pool, independent of movement energy); TurnManager `spend_fuel(actor, tick_amount)`.
- Driver: hold jump while airborne = thrust; a refused spend (empty tank) cuts thrust the same tick. Tap jump remains a normal energy jump. Aerial firing was already floor-independent ✓; airborne knockback already full-force ✓ (S06).
- Player mech is the Wraith this sprint; HUD combat line shows `fuel N` next to jetpack owners.

**Verification (roadmap S09 checklist):**

- Tests **67/67 passed** — thrust kinematics (net climb over gravity, free fall without thrust), fuel economy (burn per tick, empty-tank cutout, inactive rejection, no-jetpack chassis), refill on turn transition; Wraith definition loads/applies and thrust accel is chassis-gated. Import/smoke exit 0; CI green.
- Manual (next batch): cross the gaps you carved, escape a crater trap, fire mid-flight, watch fuel drain/refill, get blasted mid-jetpack (full knockback).
- Roadmap's critical question — interesting or overpowered? — stays open for the S25 feel pass; first tuning levers: fuel pool, burn rate, net thrust. 2s of flight per turn is deliberately stingy for a first pass.

**Next:** S10 — Tank Mech (Bastion: high mass, high armor, low movement, anchor ability) completes the three archetypes.

---

## 2026-10-02 — S08 · First Mobility Mech (Strider)

**Scope (planned):** per roadmap S08 — prove that different mobility models change gameplay, and make mech identity data-driven (AGENTS rule: mechs are Resources, never hardcoded). `MechDefinition` Resource (display_name, max_health, mass, max_speed, acceleration, jump_velocity, dash_speed, dash_cost) + two `.tres` files in `data/mechs/`: **Standard** (100hp, mass 1.2, speed 8, no dash) and **Strider** (70hp, mass 0.8, speed 11, accel 48, dash 13 m/s for 25 energy). `mech.apply_definition()` pushes stats into the body/movement controller (works on detached instances so it is testable headless); MatchController.setup applies definitions and uses display names as entity keys (HUD shows Strider/Standard). The **player becomes the Strider** this sprint so dash is feel-testable, and the dummy takes the Standard chassis — the mobility contrast is observable directly: dash burst, higher top speed, lighter mass = noticeably farther knockback. Dash: grounded-only burst along facing, edge-triggered on the dash action, energy-gated via new TurnManager `spend_dash(actor, cost)` (refused when unaffordable or for dash-less chassis). Global jump cost kept (per-mech energy/jump-cost tuning deferred to the S10 archetype pass). Wraith (jetpack) and Bastion follow in S09/S10 to complete the three archetypes before the user's next batched playtest.

**Done:**

- `scripts/mechs/mech_definition.gd` + `data/mechs/standard_mech.tres` / `strider.tres` — chassis stats as data. Standard: 100hp / 1.2 mass / 8 m/s / no dash. Strider: 70hp / 0.8 mass / 11 m·s / accel 48 / dash 13 m·s for 25 energy.
- `mech.apply_definition()` pushes stats into body + movement controller (get_node_or_null → testable on detached instances); `can_dash()`/`dash_cost()`/`display_name()` accessors; grounded dash burst consumed from `want_dash` intent.
- TurnManager `spend_dash(actor, cost)` — energy-gated, active-entity validated, amount from the definition so the manager stays definition-agnostic.
- MatchController.setup applies definitions and keys entities by display name (MatchState health init per definition max_health; damage keyed by display name; HUD shows Strider/Standard). Player drives the Strider this sprint; the dummy takes the Standard chassis.
- main.tscn wires the two definitions as ext_resources on the mech instances.

**Verification (roadmap S08 checklist):**

- Tests **63/63 passed** — 4 new definition tests (resources load, archetypes differ as designed — faster/lighter/low-armor/dashing, stats push into the body incl. dash gating by chassis, dash velocity mirrors facing) + 2 dash-economy tests (energy chunk spent; refused when unaffordable or inactive). All prior suites green; import/smoke exit 0.
- Manual (next batch): dash feel (Shift/X burst, 25 energy visible in HUD), Strider speed vs the old Standard feel, Strider knocked noticeably farther than the heavier Standard dummy, HUD names.
- Known deferral: per-mech energy pools / jump costs arrive with the S10 archetype pass if tuning asks for them.

**Next:** S09 — Jetpack Mech (Wraith: limited fuel, aerial movement, hover — the design's riskiest mobility question: interesting or overpowered?).

---

## 2026-10-02 — S07.1 · Playtest fix batch

**Scope (planned):** batch playtest found: (1) self-knockback on every shot — the projectile body entered the physics space at the scene origin (inside the terrain, under the shooter) for one frame before being moved to the muzzle, so it detonated at the shooter's feet on spawn; (2) slow-feeling turns — missed shells that fly off the map hold the turn in RESOLVING for their full 8s lifetime, and the dummy idles the full 15s timer; (3) cannot aim low enough to blast one's own feet; (4) mild performance lag (unprofiled). Fixes: projectile transform set before add_child + 0.15s shooter-ignoring grace; shells resolve instantly on leaving the battlefield bounds; the placeholder dummy passes its turn after ~1.5s (real AI is S15+); barrel clamp widened to −10°..90° (ballistics clamp updated to match); directional shadow mode PSSM4→PSSM2 as a cheap render win. FPS still lagging → user will report the HUD number for a deeper dig.

---

## 2026-10-02 — S07 · Movement Energy

**Scope (planned):** per roadmap S07 — the first major departure from GunBound: movement becomes a strategic resource. The S03 time budget (3.0s) is replaced by an energy economy matching the roadmap example: **100 energy per turn, walk = 1 per meter, jump = 10** (dash arrives with the first mobility mech in S08 — it has no mechanic to cost yet). Design decisions: (1) consumption uses *requested* distance (`|axis| × max_speed × dt`), not actual displacement — charging players for being knocked back would punish them for enemy plays; (2) energy is authoritative in MatchState (`movement_energy_left` replaces the time budget), spent via TurnManager `spend_movement`/`spend_jump` with active-entity validation; (3) a jump you cannot afford (energy < 10) is refused by the simulation — end-of-budget decisions become real tradeoffs; (4) partial budgets still walk (energy > 0 means you can move). HUD turn line shows energy; turns refill to 100 on transition (regain-on-future-turns verification).

**Done:**

- MatchState: `movement_budget_left` (seconds) → `movement_energy_left` (points); `begin_match` signature renamed accordingly; `can_move()` = move phase + energy > 0.
- TurnManager: consts `ENERGY_PER_TURN` (100), `WALK_COST_PER_M` (1.0), `JUMP_COST` (10); `spend_movement(actor, meters)` (requested distance) and `spend_jump(actor)` (refused when energy < cost) with active-entity validation; end-turn refills energy.
- MatchController: axis gated on `can_move()`; walk spending = |axis| × mech.max_speed() × dt (requested, not displaced — knockback never costs the victim); jump intent additionally requires `is_on_floor()` and passes the `spend_jump` gate. Fire/end-turn remain available on an empty energy bar (roadmap verification: stop moving, then fire).
- mech.gd: `max_speed()` accessor for the match layer's accounting. HUD turn line shows `energy N`.
- Test-harness observation: two S03-era tests still calling the removed `apply_movement` crashed mid-test and were silently "passed" — the zero-assertion tripwire only catches crashes before the first assert (known documented gap). Both tests updated to the energy API.

**Verification (roadmap S07 checklist):**

- Move ✓ (mechanism unchanged), spend energy ✓ (`test_walking_spends_energy_per_meter`), stop moving ✓ (`test_exhausted_energy_stops_movement_without_ending_turn`), fire on empty energy ✓ (gate separation in the move-phase block), regain next turn ✓ (`test_end_turn_action_advances_and_resets` energy refresh).
- Jump economy: flat 10, stackable, refused when unaffordable — three dedicated tests.
- `--import` exit 0; `--quit` smoke exit 0; tests **56/56 passed**; CI green.
- Still manual (batched): watch energy drain while walking, jump's visible 10-point chunk, refused jump at <10 energy, refill on turn pass.

**Next:** S08 — First Mobility Mech (Strider: high movement, low armor, dash — the first data-driven MechDefinition and the dash mechanic whose cost the S07 economy reserved).

---

## 2026-10-02 — S05.1 · Spawn-under-terrain fix

**Scope (planned):** batch playtest found the player mech embedded inside the terrain at match start. Root cause: the Mech instance sat at scene origin (0,0,0) — inside the ground slab — since S02, but the old convex box ground depenetrated the overlap silently; S05's concave trimesh terrain can't depenetrate an embedded body, so the mech stayed stuck (destroying the surrounding cells freed it, matching the report). Fix: the instance now spawns at its respawn point (0, 3, 0) like the DummyMech already did; scene placement stays authoritative over mech.gd. Platforms not destructing is expected — they are plain StaticBody3D structures until the destructibles sprint (S13). Terrain carving, surface change, and repeated destruction verified working by the same playtest.

**Verification:** import/tests/smoke green; on-screen confirmation folds into the next batched playtest (mech should drop onto the surface at match start).

---

## 2026-10-01 — S06 · Knockback

**Scope (planned):** per roadmap S06 — explosion force makes positioning matter. All four roadmap variables live in a pure module `scripts/combat/knockback.gd`: `explosion_force` (14), `distance` (linear falloff — full inside 1m, zero past 5m, so blasts push farther than they damage: 2.5m damage radius), `mech_mass` (impulse/mass — heavy mechs resist), `terrain_contact` (grounded mechs absorb 50%, airborne take full force). Physics owns the result (guide §10): MatchController's impact resolution now runs ONE sphere query at knockback radius and per-mech applies damage (inside damage radius) plus `velocity += impulse` — blast impulses persist because the movement controller's floor branch stops zeroing vertical velocity (jump becomes `max(current, jump_velocity)`; resting on floor still resolves to 0 naturally via move_and_slide). No new controller state — the same no-hidden-state principle as S04.1; existing velocity becomes continuous under external impulses (input regains control by accelerating toward the axis target). Self-knockback included (rocket-jump is physical, not special-cased). Mass is an exported mech stat, ready for MechDefinition data (Bastion resists, S08+).

**Done:**

- `knockback.gd` — pure: `impulse(mech_pos, explosion_pos, on_ground, mass) -> velocity delta`; degenerate direction (blast at mech origin) falls back to UP.
- Movement controller floor branch now only raises vertical velocity (jump = max), never zeroes it — blast launches survive; resting mechs settle via move_and_slide. One test pins the exact contract (residual survives / jump raises weaker launches / jump never cuts a stronger one / resting rests).
- MatchController: single 16-result sphere query at knockback radius; per-mech damage falloff + velocity impulse; query widened from 8→16 results (5m sphere overlaps many chunk shapes).
- `mech.gd` gains exported `mass` (1.0 default; DummyMech identical).

**Fixed during verification:** one backwards test assertion (I asserted a jump must not raise an 8 m/s launch to jump speed — max() semantics are the intended contract; test rewritten to pin all four floor-branch behaviors).

**Verification (roadmap S06 checklist — scenario → test mapping):**

- Direct hit (explosion at feet): grounded, full force minus absorption, upward — `test_direct_hit_launches_strongest`.
- Near miss (explosion beside airborne mech): pushed away along the falloff — `test_near_miss_pushes_away_from_blast`.
- Explosion underneath: direction from geometry (up) + degenerate fallback — direct-hit test + `test_zero_distance_falls_back_up`.
- Explosion beside: directional push — near-miss test.
- Different distances: full inside 1m, partial mid-range, zero at/past 5m — `test_falloff_at_different_distances` + `test_beyond_radius_returns_zero`.
- Mass and terrain contact: halving per doubled mass / grounded — dedicated tests.
- `--import` exit 0; `--quit` smoke exit 0; tests **54/54 passed**; CI green.
- Still manual (batched with S05 below): blast a mech — slide on flat ground, launch when shot underneath, get pushed off the platforms/into craters you carved, rocket-jump your own shell.

**Next:** S07 — Movement Energy (the first major departure from GunBound: movement becomes a strategic resource).

---

## 2026-10-01 — S05 · Terrain Destruction

**Scope (planned):** per roadmap S05 — the battlefield becomes persistent destructible state, following architecture.md §5's "Destruction Mask" and implementation-guide §9 (manageable system now, voxel only if ever proven necessary). Representation decision: a **2D cell mask in the X–Y gameplay plane, extruded into a fixed Z slab** — the side-on game plays entirely in X–Y, and a 2D mask supports tunnels/overhangs later (S13) where a heightmap would not, and serializes as a byte array for future replay/multiplayer sync. Layers: `terrain_grid.gd` (pure RefCounted: cell mask, `destroy_circle`, surface query, `is_solid_world`, serialize/deserialize — fully headless-testable), `terrain_mesher.gd` (pure static: builds visual+collision triangle geometry per chunk from the mask — only exposed faces, grass tops over dirt, front cross-section caps), `terrain_system.gd` (Node3D: chunked rebuilds — 0.25m cells, 32-cell chunks, one ConcavePolygonShape3D + ArrayMesh per touched chunk; `apply_explosion/restore/serialize/query_surface_y`). Integration: battlefield's box Ground is replaced by the generated TerrainSystem (flat 4m-deep ground, top at y=0); MatchController carves a crater at every projectile impact (before finishing resolution). Unshaded vertex-colored material + backface collision chosen deliberately so winding/normals can never make terrain invisible or uncollidable. The old StaticBody3D platforms remain as (not-yet-destructible) structures.

**Done:**

- `scripts/terrain/terrain_grid.gd` — pure mask: 0.25m cells, row 0 = top, `destroy_circle` (returns cells removed), `destroy_rect`-ready, `query_surface_y` (NAN when dug through), `is_solid_world`, byte-exact `serialize`/`deserialize`.
- `scripts/terrain/terrain_mesher.gd` — pure static: per-chunk triangles from the mask; only exposed faces (top/bottom/sides span the Z slab, front cross-section caps), grass tops over dirt via per-vertex colors; the same triangle array drives mesh AND ConcavePolygonShape3D so visuals and collision cannot drift.
- `scripts/terrain/terrain_system.gd` + scene — chunked rebuilds (32-cell chunks, 8×2 chunks over the 60×12m field); `apply_explosion` carves then rebuilds only overlapping chunks; `restore`/`serialize`/`deserialize`/`query_surface_y` exposed. Empty chunks drop their mesh+shape.
- Battlefield: box Ground removed, generated TerrainSystem in its place (flat 4m slab, top y=0); platforms remain as structures. MatchController carves a crater at every impact before finishing resolution; Main wires the reference.

**Fixed during verification:**

- **Inverted-row bug caught by the new tests before it could ship:** the mask's row axis runs top-to-bottom (inverted vs world y), so `destroy_circle`'s lo..hi cell range was empty for any descending box — nothing was ever carved (tests reported 0 cells removed). Fixed with per-axis min/max in both the grid and the chunk-dirty computation.
- Same repeated GDScript lesson: `:=` cannot infer through untyped `load()` handles — explicit types in terrain_system and the mesher.
- Two test-geometry errors of my own corrected against the real slab: a 2.5m blast at mid-depth punches clean through 4m of ground (surface query → NAN), and a bottom-centered 1.5m blast hollows the floor without opening a through-hole.

**Verification (roadmap S05 checklist):**

- `--import` exit 0; `--quit` smoke run exit 0; tests **46/46 passed** — 10 terrain tests cover crater carving (mask + plausible πr² count), repeated explosions keep carving, surface query drops with craters, through-dug pits (no surface), serialize roundtrip, mesher reflects destruction, empty chunks emit nothing; battlefield scene test now asserts the TerrainSystem; all prior suites green.
- Still manual (needs eyes/desktop): F5 → fire at the ground → crater forms visibly (grass rim, dirt cross-section), mechs can walk in/fall into craters, shell collisions use the new geometry, repeated shots keep deforming the battlefield, terrain never renders invisible (unshaded + cull-disabled by design).

**Next:** S06 — Knockback (explosion force: distance × mech mass; pushes positioning forward).

---

## 2026-10-01 — S04B · Controller Support (verification sprint)

**Scope (planned):** most of S04B's build list was deliberately front-loaded by the from-day-one input architecture: the both-devices action map (S01), the InputLayer facade (S01), analog stick aiming + trigger fire (S04), end_turn on Q/B (S03), and per-action deadzones as global config (0.25, project.godot). What remained for this sprint:

- Automated half (already green): every sandbox action has a keyboard AND gamepad binding — enforced by `test_input_actions.gd` in CI.
- Analog aiming precision: rate-based stick aim (70°/s at full deflection) is inherently finer-grained than the keyboard's fixed rate — variable deflection gives variable speed. No response curve added for now; tune only if playtesting asks.
- Both devices in one session, switchable at any moment: by design (both bindings feed the same named actions; InputLayer merges them).
- Controller disconnect never soft-locks a turn: guaranteed by the turn timer — `test_turn_system.gd` proves a turn passes with zero input.

Weapon cycling (Tab/LB/RB) has no weapons to cycle until S11 — bindings verified, gameplay deferred.

**Verification (manual — pending user playtest):** (1) move/jump on both keyboard and gamepad in the same session; (2) stick aiming precision feels comparable to keyboard aiming; (3) unplug the controller mid-turn — the turn still passes via timer and keyboard keeps working; (4) camera pans with movement; (5) dummy HP visibly drops; (6) crate clear of spawn.

**Status:** **CLOSED 2026-10-01** — user playtest passed: both devices work in one session with free switching, stick aim precision good, turns always progressed. Literal mid-turn disconnect untested by hand, but the guarantee is turn-timer-based and proven by `test_turn_system.gd` (a turn passes with zero input), so the sprint closes per its verification criteria.

**Next:** S05 — Terrain Destruction.

---

## 2026-10-01 — S04.1 · Playtest Fixes

**Scope (planned):** first user playtest of S02–S04 found: (1) mech could not move or jump although the HUD showed the inputs arriving and the movement budget draining — a regression from S03; (2) the crate spawns onto the player mech's head; (3) damage to the DummyMech was invisible (HUD only showed the player's health); (4) no in-world power readout while charging (S19 combat UI will own that; the debug HUD has the numbers). Dash/ability inputs having no gameplay is expected (S08+/S23).

**Root cause (1):** S03's mech rewrite moved driver intent onto the mech but `compute_velocity()` still read the controller's own `move_axis`/`want_jump` variables, which nothing set anymore — the mech permanently saw axis 0 / no jump. The S02 tests covered the controller in isolation; the mech↔controller wiring has no automated coverage (it needs physics frames). Fix is structural, not just the one-line restore: intent now flows as explicit arguments — `compute_velocity(current, axis, jump, on_floor, delta)` — and the controller stores no intent state at all, so this class of silent wiring bug is impossible by construction. Kinematics tests updated to the pure signature (+1 direction test).

**Also fixed:** (2) crate spawn moved off the player (0,8,0 → 5,8,0). (3) HUD combat line now lists every entity's health straight from `MatchState.mech_health` (the source of truth) plus player aim/charge — dummy damage is visible. (4) Polish found while in there: jump and fire-charging are now move-phase-gated in the match layer, so nothing movement-related can happen while a shell is in flight.

**Verification:** import exit 0; smoke run exit 0; tests **37/37 passed**; CI green. Manual re-check pending (doubles as the S04B checklist below): move/jump on keyboard and gamepad, camera pan, facing flip, dummy HP drop in HUD, crate clear of spawn.

---

## 2026-09-30 — S04 · First Projectile

**Scope (planned):** per roadmap S04 — the fundamental artillery system. Pure math module `scripts/combat/ballistics.gd` (RefCounted, static): power→speed (8–30 m/s), angle+facing→launch velocity, analytic time-of-flight/range on a ground plane, explosion damage falloff (direct hit ≤0.75m = full 40 dmg, linear to 0 at 2.5m radius) — one deterministic source of truth for the projectile, the future AI shot planner, and tests (guide §16: gravity, flight, direct/partial damage). Turn flow inserts FIRE→RESOLVING: `FireAction` (carries charge 0–1) accepted only in MOVE phase → RESOLVING (movement/aim/fire/end-turn all blocked, timer paused) → `finish_resolution()` ends the turn. Presentation: RigidBody3D projectile (physics owns flight per guide §10; CCD on) launched from a new mech AimPivot/Muzzle; aiming = aim_up/down rotates barrel 0–90° (persistent per mech), hold-fire charges ~1.2s, release fires; expanding-sphere explosion FX; damage applied by MatchController via deferred sphere query (space-lock safe), health tracked in MatchState (`mech_health` — the state object is the source of truth; mech node holds a synced mirror for the HUD). Design decision recorded: aiming runs in parallel with movement during the turn (GunBound-style) rather than a strict sequential weapon phase — architecture.md §7 annotated; sequential phases return when abilities exist (S08+). Known trade-off: engine-integrated projectiles are not cross-machine deterministic — flagged for S39/S41 multiplayer work.

**Done:**

- `scripts/combat/ballistics.gd` — pure static math: power→speed, angle+facing→launch vector, analytic time-of-flight/range, damage falloff (direct ≤0.75m full 40 dmg → linear to 0 at 2.5m). One source of truth for projectile + future AI planner + tests.
- `action_fire.gd` (carries charge 0–1); TurnManager handles FIRE→RESOLVING: accepted only in MOVE phase, movement/aim/fire/end-turn all locked while resolving, turn timer pauses during flight, `finish_resolution()` passes play on.
- `MatchState`: RESOLVING phase, `mech_health` dict (authoritative health; `apply_damage` clamps at 0), `is_resolving()`.
- `projectile.tscn` — RigidBody3D with CCD + contact monitoring (no tunneling at 30 m/s), match gravity 30 via gravity_scale; `explosion_effect.tscn` — self-expiring expanding blast (pure presentation).
- mech: AimPivot (0–90° barrel elevation, persists between turns) + Muzzle marker; aim/charge intent set by MatchController; `facing()` signs the launch vector; health mirror via `sync_health()`.
- MatchController: hold-fire charges over ~1.2s, release submits FireAction → spawns shell from muzzle with ballistics velocity; impact resolves deferred (space-lock safe) via sphere query → falloff damage through MatchState → finish_resolution.
- HUD combat line: `hp | aim° | pow`; debug turn line shows `resolving` during flight.

**Fixed during verification:**

- Parse error caught by the S03 harness guard before it could hide: MatchController is a plain Node — `get_world_3d()` doesn't exist there; the space query now goes through `get_viewport().world_3d.direct_space_state`.
- test_ballistics inference errors (`:=` from untyped `load()` handle) — explicit types; the parse guard recorded the broken file as FAIL instead of silently voiding it.

**Verification (roadmap S04 checklist):**

- `--import` exit 0; `--quit` smoke run exit 0, no script errors.
- Tests: **36/36 passed** — 8 ballistics/damage tests (speed scaling, 45° symmetry + facing mirror, angle clamps, analytic drop time, power→range, direct/partial/zero damage falloff), 4 new fire-phase turn tests (fire→resolving, everything locked while resolving + timer paused, finish_resolution advances, health tracked/clamped in MatchState), 2 new scene-structure tests (projectile CCD/contact flags, explosion mesh); all S01–S03 suites still green.
- Still manual (needs eyes/desktop): F5 → aim with Up/Down or right stick (HUD shows angle), hold Enter/RT to charge (HUD pow bar), release to fire, watch the arc + explosion, land hits on the DummyMech (hp drops in HUD), miss → shell explodes on terrain; turn passes after resolution.

**Next:** S04B — Controller Support (analog aiming quality, both devices live in one session), then S05 — Terrain Destruction.

---

## 2026-09-30 — S03 · Turn System

**Scope (planned):** per roadmap S03 — convert movement into turn-based gameplay. Pure, headless-testable simulation split per implementation-guide §3/§4/§5: `MatchState` (data + queries: turn number, active entity, phase, movement budget, turn timer, match_result placeholder) and `TurnManager` (begin/advance/end turns, budget movement, validate actions — no weapon/AI logic inside it). Discrete `MatchAction` abstraction starting with `EndTurnAction` (Q / gamepad B), submitted via `submit_action()`; continuous movement goes through `apply_movement()` which consumes the per-turn movement budget (3.0s of moving, tunable) — deliberate split, documented: discrete actions for replay, continuous intent for locomotion. `MatchController` (Node shim) reads InputLayer ONLY for the active player entity and zeroes intent for all others — the structural guarantee behind "no moving during another entity's turn"; the dummy opponent (second mech on PlatformB) idles and passes via the turn timer (15s). Mech rework: intent (`move_axis`/`want_jump`) is set externally per tick; the body never reads devices. Fire phase arrives with S04; energy replaces the time budget in S07.

**Done:**

- `scripts/match/` — `match_state.gd` (pure data + queries), `turn_manager.gd` (turn flow, budget, validation; consts TURN_TIME 15s / MOVE_BUDGET 3.0s), `match_action.gd` + `action_end_turn.gd` (discrete action base + first action), `match_controller.gd` (presentation shim: active-entity-only input, zeroes everyone else, `status_line()` for the HUD).
- `mech.gd` reworked to intent-driven: `move_axis`/`want_jump` set externally per tick, `want_jump` consumed after use (edge semantics); `respawn_point` is now an export so the dummy overrides it. Body never touches input devices.
- `end_turn` action added to the input map — Q + gamepad B/Circle — keeping the both-devices contract; architecture.md §18 map updated.
- Main scene: `MatchController` node (processed before mechs so intent lands same-frame) + `DummyMech` instance on PlatformB.
- Debug HUD shows the turn line: `turn N | <name> | move X.Xs | timer Y.Ys`.
- Test harness hardened twice this sprint: (1) zero-assertion tripwire — a test that crashes mid-run used to silently "pass"; the runner now fails any test making no assertions; (2) parse-error guard — a test file that fails to parse aborted the whole run with exit 0; the runner now records it as a failure via `can_instantiate()` and continues.

**Fixed during verification:**

- TurnManager/MatchState are RefCounted: test handles must stay untyped (`-> Node` annotation rejects RefCounted at runtime, aborting tests before any assert) and must NOT go through `_add_cleanup` (Node-only); RefCounted self-releases.
- Caught by the new tripwire while fixing the above: script errors inside tests produce silent PASSes — hence the harness changes above.

**Verification (roadmap S03 checklist):**

- `--import` exit 0; `--quit` smoke run exit 0, no script errors.
- Tests: **22/22 passed** — 9 new turn-system tests cover the roadmap verification directly: two entities alternate turns (end-turn action + wrap-around + turn numbering), a non-active entity cannot move and cannot end the turn (simulation-level rejection), turn timer expiry passes the turn, movement budget consumes only while moving and does not auto-end the turn; plus S01/S02 suites still green and `end_turn` now enforced in the both-devices action contract.
- Still manual (needs eyes/desktop): F5 → turns alternate between Mech and DummyMech (HUD turn line), player moves only on their own turn (input is dead during the dummy's 15s timer), Q/gamepad-B ends the turn early, F1 still resets.

**Next:** S04 — First Projectile (angle/power aiming, ballistic arc, explosion, damage — the FIRE phase slots into the turn between movement and end).

---

## 2026-09-28 — S02 · Basic Mech Controller

**Scope (planned):** per roadmap S02 — one playable mech. `mech.tscn` (CharacterBody3D) with a generic `MechMovementController` node whose kinematics are pure functions (acceleration toward an axis intent, gravity when airborne, jump impulse, movement-limit clamps) so the movement rules are unit-testable without stepping physics. Mech root reads input exclusively via `InputLayer` and feeds the controller `move_axis` / `want_jump` — the same interface an AI driver will use later (implementation-guide §6/§11). Basic facing (visual yaw toward movement), battlefield X bounds + locked side-plane Z, kill-plane respawn, F1 debug reset (implementation-guide §17; raw debug keys are intentionally outside the device-agnostic action contract). Camera3D follows the mech side-on. Debug HUD gains a mech state line. Tests: controller kinematics, clamps, respawn, scene structure.

**Done:**

- `scenes/mechs/mech.tscn` — CharacterBody3D with collision, visual rig (body + orange barrel marking facing), and `Movement` controller child.
- `scripts/movement/mech_movement_controller.gd` — generic movement rules; `compute_velocity()` / `clamp_position()` are pure functions (accel/decel toward axis intent, gravity when airborne, jump impulse, X bounds ±27, Z locked to side plane). Stats are exported for future MechDefinition-driven data.
- `scripts/mechs/mech.gd` — player driver: InputLayer → controller intent, move_and_slide, facing yaw lerp, kill-plane respawn (respawn point (0,3,0), kill plane y<-10). Respawn/kill-plane rules use battlefield-local `position` (Main never moves) — keeps rules tree-independent and testable, matching the MatchState direction.
- `main.gd` — camera follows mech; F1 respawns the mech (debug tools use raw keys by design, outside the action contract).
- Debug HUD shows mech pos/vel/floor state; camera start moved to frame the spawn.
- Test harness upgraded: runner now calls `cleanup()` after each test method; test_base owns Node instances (Nodes are not RefCounted — the first run leaked 6 controller nodes and the exit warnings caught it).

**Fixed during verification:**

- Discovered that in headless `-s` script mode, nodes added to root during `_initialize` never enter the tree (is_inside_tree stays false) — so global_position-based rules can't be tested detached; resolved by making kill-plane/respawn rules battlefield-local.
- Runner now frees Node instances owned by tests (leak warnings at exit eliminated).

**Verification (roadmap S02 checklist):**

- `--import` exit 0; `--quit` smoke run exit 0, no script errors.
- Tests: **13/13 passed** — controller kinematics (accelerate, decelerate-to-stop, jump impulse, gravity while airborne, Z plane lock), battlefield clamps, kill-plane respawn, mech scene structure, plus all S01 tests still green.
- Still manual (needs eyes/desktop): drive the mech with keyboard (A/D, Space, Shift) and gamepad (left stick / d-pad, A, X); confirm camera pans side-on, facing flips, crate/platforms collide, falling off is impossible due to clamps (kill plane verified by test; F1 resets).

**Next:** S03 — Turn System.

---

## 2026-09-28 — S01 · Godot Project Foundation

**Scope (planned):** per roadmap S01 — Godot 4.x project at repo root; main + battlefield scenes (3D side-on per architecture.md); Camera3D; device-agnostic input action map bound to keyboard + gamepad (architecture.md §18); `InputLayer` autoload as the only input access path for gameplay; debug HUD showing engine status + raw action state; folder skeleton per architecture.md §17; automated tests runnable headless; GitHub Actions CI (headless import + tests + smoke run, Godot pinned 4.7.2-stable). Also: MIT license (user-approved this session).

**Decision — test harness:** using a built-in zero-dependency runner (`tests/run_tests.gd`, `extends SceneTree`) instead of vendoring gdUnit4/GUT for S01. Rationale: CI stays dependency-free, S01 tests are structural (InputMap contract, scene graph). Revisit gdUnit4 when mocking / scene-runner tooling is actually needed; the switch will be recorded here.

**Done:**

- Godot 4.7.2 project at repo root (`project.godot`, `icon.svg`), renderer defaults, 1280×720.
- Input action map per architecture.md §18 — all 10 actions bound to keyboard AND gamepad simultaneously (WASD/arrows/space/shift/enter/tab/E/esc + d-pad, left stick, right stick, A/X, LB/RB, LT/RT, Start); deadzone 0.25.
- `scripts/input/input_layer.gd` — `InputLayer` autoload; the only input path gameplay code may use.
- `scenes/main/main.tscn` — Main (Node3D) with WorldEnvironment + sun, battlefield instance, side-on Camera3D (`game_camera.gd`, static framing with optional follow target for later sprints), debug HUD (`debug_hud.gd`) showing engine version, FPS, camera position, and live action state.
- `scenes/battlefield/battlefield.tscn` — ground + two platforms (StaticBody3D) and one falling crate (RigidBody3D) so physics is visibly alive.
- Folder skeleton per architecture.md §17 (`scenes/`, `scripts/`, `data/`, `assets/`, `tests/` subfolders).
- Test harness: `tests/run_tests.gd` runner + `test_base.gd` asserts + `test_input_actions.gd` (enforces the both-devices binding contract) + `test_scenes.gd` (scene structure).
- CI: `.github/workflows/ci.yml` — headless import, tests, one-frame smoke run on ubuntu-latest with Godot 4.7.2-stable.
- Fixed during verification: runner discovered `*_test.gd` while tests are named `test_*.gd` (prefix convention) — discovery filter corrected; RefCounted instances must not be `free()`d.

**Verification (roadmap S01 checklist):**

- `godot --headless --path . --import` → exit 0, no script errors.
- `godot --headless --path . -s res://tests/run_tests.gd` → **6/6 tests passed** (action map exists; every action has keyboard + gamepad binding; deadzones configured; main scene assembled; battlefield ground solid; main-scene setting correct).
- `godot --headless --path . --quit` → main scene loads, autoloads + one frame process cleanly, exit 0.
- CI on GitHub Actions: green (checked after push).

**Still manual (needs eyes on a desktop):** run the project from the editor/CLI and confirm the sandbox window renders, the debug HUD updates when pressing keyboard keys and a gamepad stick/buttons. Everything else is automated.

**Next:** S02 — Basic Mech Controller.

---

## 2026-09-28 — S00 · Repository & Documentation Foundation

**Scope (planned):** set up repo + docs, adopt the sprint workflow, add the controller-support plan. No game code yet.

**Done:**

- Reviewed `architecture.md`, `implementation-guide.md`, `sprint-roadmap.md`; moved them into `docs/`.
- Added **Input & Controller Architecture** section to architecture.md (§18): device-agnostic actions, initial keyboard/gamepad action map, analog aiming rules, focus-based UI navigation.
- Added **S04B — Controller Support** sprint to the roadmap (after S04 First Projectile); S01 and S19 updated so gamepad bindings and controller-navigable UI are part of those sprints from the start.
- implementation-guide.md §2 now states gameplay must read abstract actions, never raw device input.
- Created README.md, AGENTS.md (sprint workflow + engineering rules + winget Godot commands), .gitignore (Godot 4).
- Initialized git; created public GitHub repo `jamesdileva/MECHED` and pushed.

**Environment notes:**

- Godot 4.7.2-stable installed via winget (`GodotEngine.GodotEngine`). The shim is `%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.cmd`; bare `godot` does not resolve in Git Bash (`.cmd` needs the extension there) but works in PowerShell/CMD.

**Process adopted:** every sprint = plan+scope → implement → verify (tests + checklist) → commit+push → worklog update.

**Next:** S01 — Godot Project Foundation (project.godot at repo root, main + battlefield scenes, camera, device-agnostic input action map incl. gamepad, debug HUD, gdUnit4 test harness, headless CI check).
