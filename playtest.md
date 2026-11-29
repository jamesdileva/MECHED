# MECHED Playtest — S08–S18 Batch

Date of build: after S18 (AI Difficulty). Everything below is in the game unless marked **not built yet**.

## How to run

- Open the repo root in Godot and press F5, or run `godot --path .` from the repo folder — you land on the **main menu**.
- Flow: FIGHT → pick your mech (stats panel updates on focus) → set AI DIFFICULTY → CANYON → battle. **REMATCH** / **MAIN MENU** appear on the victory overlay.
- Controller: dpad/left stick walks the menus, A/Cross selects.
- Read the debug HUD (top-left) for dev detail — or press **F3** to hide it and play off the combat UI alone.

## Two config swaps before playing (both one-liners)

- **Change the AI's chassis**: `scenes/main/main.tscn` → DummyMech node → `definition = ExtResource(...)`.
- **Change your mech / AI difficulty**: in-game now — mech select screen. (Defaults: you = Standard, AI = Standard on Normal.)

## Not built yet — don't report as bugs

- Map select now lists three battlefields, but they share one tileset/visual style (S22 hazards and S45 visuals differentiate them further).
- Hazards are prototyped (zones + barrels per the roadmap's evaluate-and-keep rule); no lava animations, no electric zones or wind tunnels (evaluated and dropped — they don't create distinct decisions).
- No dedicated victory screen beyond the overlay ("VICTORY/DEFEAT" + rematch/menu).
- The AI pilots a Standard chassis and doesn't drive the new S23 abilities (ability-driving AI is future work); the AI does still anchor (Normal+).
- No sound, no tutorial. The AI does not yet model barrels as targets (S35 tactical search territory).

## Checklist

### 1. Match basics
- [ ] Turns alternate you ↔ AI; energy refills each turn; timer counts down and re-rolls **wind** (arrow + strength in the match line).

### 2. Movement per chassis (swap the definition line to compare)
- [ ] Bastion: heavy, slow (5 m/s), jump feels weak; **E anchors** — blast-immune but immobile; toggles off with E or turn end.
- [ ] Strider: fast (11 m/s), light — knockback shoves it far; **Shift/X dash** (25 energy).
- [ ] Wraith: **hold Space in the air to fly** — fuel drains, refills next turn; fire mid-flight.

### 3. Weapons (Tab / LB / RB cycles — HUD badge shows the armed weapon)
- [ ] Rocket: baseline arc.
- [ ] Grenade: slower, **bounces twice** off terrain, digs bigger craters.
- [ ] Energy Shot: fast, flat (low gravity), small blast, barely scratches terrain.
- [ ] Transformations: Bastion fires **Siege Rocket** (slow, heavy, huge crater), Strider **Split Rocket** (3 shells), Wraith **Guided Rocket** (curves toward you) — check the HUD name changes.

### 4. Terrain (S13)
- [ ] Tiered hill west: ramps are **walkable** (45° slopes); high ground changes your angles.
- [ ] **Tunnel** through the hill: walk through it; shoot its roof to collapse passages.
- [ ] **Cover wall** mid-field: blocks low shots.
- [ ] **Ravine + bridge** (east): shell the **pillar under the bridge** → the deck drops; crossing then needs the jetpack or a leap.
- [ ] **Plateau + cliff** over the ravine: knock enemies off the edge.

### 5. Knockback & explosions
- [ ] Blasts push mechs (away from the blast; airborne = full force; grounded = half).
- [ ] Blast near an edge = shove-off kills; anchored Bastion ignores it.

### 5b. Environmental hazards (S22)
- [ ] **Canyon**: the ravine bottom is now lava (glowing red slab) — shelling the bridge or shoving someone off the plateau edge drops them into it; watch their HP tick down while they're in it.
- [ ] **Industrial Ruins**: the broken-floor pit burns too; **two barrels** stand near the rubble and the tower — shoot one and it detonates (blast damages and shoves anything nearby; barrels chain into each other if clustered).
- [ ] Zones are neutral: standing in lava burns the AI exactly as hard as you.
- [ ] Islands ship no hazards (the void does that job).

### 6. Wind (S14)
- [ ] Fire into a headwind → falls short; tailwind → sails long; wind re-rolls every turn.

### 7. AI (S15–S18) — the main event
- [ ] **S15**: AI walks to range, aims, fires, damages you, and can finish the match (0 HP → result line + freeze).
- [ ] **S16**: it *repositions* — walks to the hill / cover instead of firing from the flats, avoids standing at the ravine edge.
- [ ] **S17**: stand on the bridge — it **shells the pillar** instead of you; stand at the plateau edge — it blasts the ground behind you to shove you off.
- [ ] **S18**: try Easy → Normal → Hard → Expert (config swap). Expect: Easy is sloppy and static; Normal positions and anchors; Hard starts targeting the bridge/edges; Expert rarely misses and repositions finely.

### 7b. Mech abilities (S23) — swap chassis to feel each set
- [ ] **Bastion**: E anchors (immune + immobile, shots +30% while planted — siege bombardment); **Shift = Armor Brace** (2.5s of half damage taken, cooldown 8s, HUD shows BRACED).
- [ ] **Strider**: Shift dashes AND grants a brief **evasive window** (quarter damage taken — HUD shows EVADING); **hold E on a wall mid-air to climb** (drains energy, HUD shows CLIMBING).
- [ ] **Wraith**: hold Space = jetpack; **hold E in the air = Hover** (fall arrests, fuel drains slower); **Shift in the air = Air Dash** (25 energy, 6s cooldown, HUD shows AIR DASH countdown).
- [ ] All ability states + cooldowns show in your HUD panel (ABILITY line).

### 7c. Balance sandbox (S24) — tune without code
Edit `data/balance/balance.tres` (any text editor) and F5 — examples:
- [ ] `turn_time = 9.0` → faster turns; `energy_per_turn = 200.0` → mobile match.
- [ ] `damage_mult = 2.0` → every shell double damage; `knockback_mult = 2.5` → pinball blasts.
- [ ] `gravity = 12.0` → moon-gravity arcs (the AI re-solves for it — watch its shots adapt).
- [ ] `health_mult = 0.5` → fragile mechs. Wind cap: set per-map in the map resources.
- [ ] `charge_time` → hold-to-fire ramp speed; `shell_lifetime` → how long a missed shell stays in flight.

### 7d. Feel pass (S25) — evaluate with the slow-mo tool
Press **F2** in a match to cycle time scale 1.0 → 0.5 → 0.25 (HUD-free dev tool; resets to 1.0):
- [ ] Explosions: does the blast timing read clearly at normal speed?
- [ ] Dashes/knockback arcs: slow-mo them and judge the motion.
- [ ] Charge ramp (`charge_time`), shell flight (`shell_lifetime`, per-weapon `lifetime`): tune in balance.tres, re-run.
- [ ] Jetpack responsiveness: `jetpack_thrust`/`jetpack_burn` per chassis in `data/mechs/*.tres`.
- [ ] Report which values you'd change — final numbers land in balance/weapon data from your findings.

### 8. Match end
- [ ] Reduce a mech to 0 HP → HUD shows "X wins the match" and the match freezes.

### 9. Performance
- [ ] FPS in the debug HUD — report the number if it dips below 60 (esp. during/after explosions).

### 10. Combat UI (S19) — the main HUD
Press **F3** first to hide the debug HUD — then, per the roadmap verification, everything below should be readable from the combat UI alone:
- [ ] Turn banner (top-center): turn number + YOUR TURN / ENEMY TURN / RESOLVING; timer bar drains under it.
- [ ] Your panel (bottom-left): name + HP numbers and bar; **energy bar** drains as you walk/jump/dash and refills; **fuel bar** appears for the Wraith and drains in flight; armed weapon badge updates on Tab (incl. transformation names like [Siege Rocket]).
- [ ] **Aim readout**: angle + power % while holding fire.
- [ ] **ANCHORED badge** appears with E (Bastion) and vanishes on toggle/turn end.
- [ ] Wind indicator (top-right): arrow + strength, changes each turn.
- [ ] Enemy panel (top-right): name + HP bar tracks damage you deal.
- [ ] Match end: the banner shows the result line.
- [ ] F3 brings the debug HUD back (dev tool).

### 11. Match flow (S20/S21) — the full loop, controller-navigable
- [ ] F5 boots to the **main menu**; FIGHT and QUIT both work (QUIT closes the game).
- [ ] **Mech select**: all four chassis listed; the stats/detail panel updates as you move focus; picking **Standard for both sides** works (the AI shows as "Standard 2" — no shared HP).
- [ ] **AI DIFFICULTY** button cycles Easy → Normal → Hard → Expert and sticks into the battle.
- [ ] **Map select lists three battlefields**: CANYON (the classic layout), **FLOATING ISLANDS** (islands over the void — falls respawn you, strong wind, mind the gaps), **INDUSTRIAL RUINS** (tower + steps, broken-floor pit, a 4m-high scaffold deck you can shell off its anchors).
- [ ] In battle: the chosen map is what loads — spawns differ per map (islands drop you onto slabs, ruins spread you wide).
- [ ] In battle: your chosen chassis is what you're driving (HUD name + bars match).
- [ ] **Victory/defeat**: end the AI (or die) → VICTORY/DEFEAT overlay with focus on REMATCH; REMATCH restarts with the same setup AND map; MAIN MENU returns to the menu.

### 12. Camera system (S27)
- [ ] **Active-mech tracking**: the camera follows whoever's turn it is (watch it swing to the AI during its turn).
- [ ] **Projectile tracking**: fire a long shot — the camera chases the shell, holds briefly on the blast, then swings back.
- [ ] **Impact hold**: knockback blasts at the ruins/scaffold hold the camera on the explosion for a beat.
- [ ] **Map overview**: press **C** (or R3 stick click) to toggle the zoomed-out full-battlefield framing; press again to return.
- [ ] Framing always answers: where am I, where is my enemy, what changed?

### 13. Spectator mode (S38) — AI vs AI
- [ ] Main menu shows **SPECTATE** and **REPLAYS** under FIGHT.
- [ ] SPECTATE → the usual selects (pick a chassis + difficulty — that's AI 1) → the battle runs **both sides AI**; you watch. Camera swings per active mech, HUD tracks both.
- [ ] Both AIs take turns, shell each other, and the match ends with the overlay naming **the winner** (not VICTORY/DEFEAT); REMATCH replays the same AI vs AI setup.
- [ ] After a full match (player or spectated), check `%APPDATA%/Godot/app_userdata/MECHED/replays/` — a `match_<timestamp>.json` log exists.

### 14. Replay viewer (S37/S38) — scrub a recorded match
- [ ] REPLAYS opens the viewer; with no replays yet it says so (finish a match first).
- [ ] With a replay saved: the title names the map/mode/seed; two colored entity displays stand at their turn-start positions; health shows per entity.
- [ ] **NEXT/PREV** step event-by-event — the log panel lines up (turns, shots, damage with source, abilities, carves), health updates, and **terrain craters appear as you cross carve events** (END then START re-syncs from scratch).
- [ ] **END** jumps to the result — winner line appears; **START** returns to the clean battlefield.
- [ ] **FILE** cycles saved replays; BACK returns to the menu.

### 15. Content expansion (S43) — new roster, weapons, battlefields
- [ ] **Mech select lists five chassis** — the new **VULCAN** (glass cannon: 70 HP, fast, short jetpack, Assault Dash + Air Dash). Feel it: dash out of trouble, air-dash mid-jump to redirect, and mind that you die fast.
- [ ] **Weapon cycle (Tab) shows five weapons** on Standard-family chassis — new **MORTAR** (slow heavy lob, huge crater, big knockback) and **RICOCHET** (bounces twice — try skipping shots off walls/terrain into a target). Weapon HUD badge names them.
- [ ] Vulcan's default loadout is Rocket + Ricochet only; its Ricochet becomes **[Shredder Shell]** (twin split shot).
- [ ] **Map select lists five battlefields** — new **BROKEN MESA** (twin mesas via staircases, pre-blasted midfield craters, one crater pools lava, a collapsible stone ARCH, barrel pair on the west mesa, **windy**) and **SPIRE APPROACH** (a 6m central spire, perch platform on a pillar, flanking buttes, barrels at the spire base, **calm precision wind**).
- [ ] Broken Mesa: shell the **arch columns** to drop the deck onto whoever stands under it; race route is midfield → ridge top → east mesa; control point sits on the east mesa.
- [ ] Spire Approach: **siege target is the spire** — carve its two base anchors and the whole tower collapses; control point on the perch; race gates west butte → east butte → **spire top** (the mobility test).
- [ ] Mode select buttons show proper names for all five modes (was blank before this fix).
- [ ] Air dash gating: Strider's dash works **on the ground**, Wraith's air dash only **while airborne** (regression fix — try both).

### 16. Game feel / presentation (S45) — the tuning pass
- [ ] **Explosions feel weighty**: flash + expanding shockwave ring + sparks + smoke lingering + debris chunks + a blast light. Fire at terrain and at mechs — judge the punch.
- [ ] **Camera shake**: shots you land kick the camera, scaled by blast size (Mortar >> Rocket >> Ricochet); it settles quickly, never nausea-inducing. Shake should never fight readability.
- [ ] **Sound**: shot crack, blast boom, hit thud on damage, jump/dash whooshes, victory sting, menu clicks. Volumes sit comfortably with the SFX slider (`data/fx/fx_config.tres` `sfx_volume`).
- [ ] **Weapon trails**: shells leave an orange wake — judge readability of long arcs (Mortar especially).
- [ ] **Fire feedback**: the barrel kicks down on release (harder at full charge) and a muzzle flash pops.
- [ ] **Hit feedback**: a mech you damage flashes white briefly.
- [ ] **Destruction feedback**: craters + debris + shake together should make terrain kills feel like events.
- [ ] Tuning knobs live in `data/fx/fx_config.tres` (particle counts, ring duration, recoil, shake intensity/decay, volume) — note anything you'd change and we tune it as a data edit.

### 17. Tutorial (S46) — the eight lessons
- [ ] Main menu shows **TUTORIAL** under FIGHT.
- [ ] The lesson list walks **MOVE → AIM → FIRE → DESTROY TERRAIN → USE MOBILITY → USE MECH ABILITY → KNOCKBACK → POSITIONING**, each with a prompt at the bottom and a lesson counter top-left; the next lesson appears as soon as the current one's action is observed (no forced order — do them out of order if you like).
- [ ] You drive the **Vulcan** (dash + air dash + jetpack); turns last 60s and there is **no wind**; the dummy doesn't take turns.
- [ ] **Terrain lesson**: blow the wall (or ground) — a crater counts.
- [ ] **Mobility lesson**: jump + hold Space for thrust (watch the fuel bar).
- [ ] **Ability lesson**: dash with Shift / X.
- [ ] **Knockback lesson**: deliberately DON'T shoot the dummy — hit the ground beside it until the blast shoves it ~1.5m. This is the roadmap's core line.
- [ ] **Positioning lesson**: walk into the green marked zone on the ledge (high ground).
- [ ] Completion shows *"you don't always need to shoot the enemy to win the turn"* + MAIN MENU button.
- [ ] Edge case: kill the dummy during practice — the tutorial ends gracefully.

### 18. Beginner AI / training (S47) — the three demo opponents
- [ ] Mech select has an **AI TRAINING** cycle under the difficulty button: OFF → MOVEMENT → TERRAIN → JETPACK → OFF.
- [ ] **MOVEMENT demo** (opponent flies the Strider): watch it deliberately reposition — it walks freely to the best ground and fires casual, dead-straight shots. Positioning should read as its whole game.
- [ ] **TERRAIN demo** (opponent flies the Bastion): it plants (ANCHORED badge), shells the **ground beside you** and structures — footing, collapse and shove-offs over direct hits. Get shoved around; it's teaching.
- [ ] **JETPACK demo** (opponent flies the Wraith): on broken maps (Broken Mesa stairs, Ruins steps) watch it **jump at ledge bases and thrust up** — aerial positioning. It pays jump energy + fuel honestly (its energy/fuel bars behave like yours).
- [ ] Difficulty/personality choices are overridden while a demo is on; switching back to OFF restores them.
- [ ] The demo works in spectate too (both sides run the profile; the right-side mech keeps its default chassis there).

## Notes

(write findings here)
