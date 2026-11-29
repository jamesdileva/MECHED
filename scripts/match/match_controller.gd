extends Node
## Presentation-facing shim for the match simulation (implementation-guide §3:
## simulation separate from presentation).
##
## Reads InputLayer ONLY for the active player entity and zeroes intent for
## every other mech — that is the structural guarantee behind "a player cannot
## move during another entity's turn". TurnManager still validates every
## submit (defense in depth). The dummy opponent has no driver: it receives
## zeroed intent and its turn ends via the turn timer until the AI (S15+)
## replaces it.
##
## Fire flow: hold fire charges (0–1 over CHARGE_TIME), release submits a
## FireAction; on acceptance the turn is RESOLVING and the projectile spawns
## from the mech's muzzle. Impact (deferred — space state is locked during
## physics callbacks) applies falloff damage through MatchState and finishes
## the resolution.

const TurnManagerScript := preload("res://scripts/match/turn_manager.gd")
const EndTurnAction := preload("res://scripts/match/action_end_turn.gd")
const FireAction := preload("res://scripts/match/action_fire.gd")
const Ballistics := preload("res://scripts/combat/ballistics.gd")
const Knockback := preload("res://scripts/combat/knockback.gd")
const PROJECTILE_SCENE := preload("res://scenes/projectiles/projectile.tscn")
const EXPLOSION_SCENE := preload("res://scenes/projectiles/explosion_effect.tscn")
const BARREL_SCENE := preload("res://scenes/hazards/explosive_barrel.tscn")
const MapHazardScript := preload("res://scripts/terrain/map_hazard.gd")
const GameModeScript := preload("res://scripts/match/game_mode.gd")
const WEAPON_ROCKET := preload("res://data/weapons/rocket.tres")
const WEAPON_GRENADE := preload("res://data/weapons/grenade.tres")
const WEAPON_MORTAR := preload("res://data/weapons/mortar.tres")
const WEAPON_RICOCHET := preload("res://data/weapons/ricochet.tres")
const WEAPON_ENERGY := preload("res://data/weapons/energy_shot.tres")
const ProjectileScript := preload("res://scripts/projectiles/projectile.gd")
const AIDriverScript := preload("res://scripts/ai/ai_driver.gd")
const AIDifficultyScript := preload("res://scripts/ai/ai_difficulty.gd")
const AIPersonalityScript := preload("res://scripts/ai/ai_personality.gd")
const MatchReplayScript := preload("res://scripts/match/match_replay.gd")
const AITrainingScript := preload("res://scripts/ai/ai_training.gd")

## Universal weapons (S11/S43): the default loadout every chassis equips when
## its definition does not name a specific one. The pool is a curated const
## — order is the gameplay default progression (starter → heavy → specialist).
const DEFAULT_WEAPONS: Array = [WEAPON_ROCKET, WEAPON_GRENADE, WEAPON_MORTAR,
		WEAPON_RICOCHET, WEAPON_ENERGY]

@export var player_index := 0
## -1 = no player (S38 spectator): every entity runs its own AI driver and
## the battle plays out AI vs AI. The battle scene sets this from
## MatchSession.spectator.
## AI difficulty preset name (S18): "Easy" / "Normal" / "Hard" / "Expert".
## Hard is the default so the S16/S17 behaviors ship enabled.
@export var ai_difficulty := "Hard"

var turn_manager
var entities: Array[Node] = []
## Per-entity AI drivers (S38): each AI mech owns one — a driver carries
## per-turn state (phase, plan, aim), which must never leak across sides.
var _ai_drivers: Array = []
## Test-injection point for the S24 balance config (null = use the autoload).
var _balance_test_cfg: Resource = null
## Live shells (S27 camera tracking): first valid one is the camera focus.
var _live_shells: Array = []
## The latest blast (S27 impact hold): {pos: Vector3, at: epoch ms}.
var last_impact: Dictionary = {}
## Shells in flight (S12 multi-shot): the turn resolves when the count
## reaches zero, no matter which shell dies first.
var _pending_shells := 0
## Destructible terrain (terrain_system.gd), wired by Main. Craters are carved
## at every projectile impact before the turn resolves.
var terrain = null
## The battle's MapDefinition (S21): wind rules apply at setup; spawns and
## bounds are applied by the battle scene.
var map_definition: Resource = null
## S22 hazards: {region, dps} zones ticked every frame, and live barrel nodes.
var _zones: Array = []
var _barrels: Array = []
## S37 replay recorder: passive — the event log is written as the match
## plays and changes no behavior. Saved to user://replays/ at match end.
var replay = null
## The turn number the replay last recorded (turn-start events fire on change).
var _replay_turn := -1


## Wires the entity list (index = turn order) and begins the match.
## Plain-Array parameter so callers can pass [$A, $B] node literals directly.
## Definitions (if assigned) are applied first and their display names become
## the entity keys used by MatchState and the HUD.
func setup(p_entities: Array) -> void:
	entities.assign(p_entities)
	_ai_drivers.clear()
	_ai_drivers.resize(entities.size())
	turn_manager = TurnManagerScript.new()
	var names := PackedStringArray()
	var used := {}
	for entity in entities:
		entity.apply_definition(entity.definition)
		# Display names are the MatchState keys: duplicate chassis choices
		# (both sides Standard, S20) must not collide.
		var base := String(entity.display_name())
		var unique := base
		var n := 2
		while used.has(unique):
			unique = "%s %d" % [base, n]
			n += 1
		used[unique] = true
		entity.display_name_override = unique
		names.append(unique)
	# S31 game mode: rule from MatchSession, objectives from the map.
	turn_manager.state.game_mode = load(MatchSession.mode_path)
	turn_manager.state.setup_mode(turn_manager.state.game_mode,
			map_definition.objectives if map_definition != null else [])
	# Balance sandbox (S24): match-level tuning from data/balance/balance.tres.
	# Test-injection point (null = use the shipped defaults file).
	var cfg: Resource = _balance_test_cfg if _balance_test_cfg != null else Balance.config
	turn_manager.turn_time = cfg.turn_time
	turn_manager.energy_per_turn = cfg.energy_per_turn
	turn_manager.walk_cost_per_m = cfg.walk_cost_per_m
	turn_manager.jump_cost = cfg.jump_cost
	turn_manager.state.wind_cap = cfg.wind_max
	turn_manager.state.gravity = cfg.gravity
	turn_manager.begin_match(names)
	# Map wind rules (S21): the definition caps the per-turn wind roll.
	if map_definition != null:
		turn_manager.state.wind_max = map_definition.wind_max
	for entity in entities:
		var entity_name := String(entity.display_name())
		var max_health: float = entity.definition.max_health * cfg.health_mult \
				if entity.definition != null else turn_manager.state.starting_health
		turn_manager.state.set_entity_health(entity_name, max_health)
		turn_manager.state.set_entity_max_health(entity_name, max_health)
		entity.sync_health(max_health)
		if entity.definition != null and entity.definition.jetpack_fuel > 0.0:
			turn_manager.state.set_fuel_limit(entity_name, entity.definition.jetpack_fuel)
		entity.apply_balance(cfg)
		# Universal weapons: definitions may narrow the loadout, otherwise
		# every chassis equips the full set.
		var loadout: Array = entity.definition.weapons \
				if entity.definition != null and not entity.definition.weapons.is_empty() \
				else DEFAULT_WEAPONS
		turn_manager.state.set_loadout(entity_name, loadout)
	_setup_hazards()
	_start_replay_recording()
	_record_replay_turn()
	add_to_group("match_controller")


## S37: opens the replay log with the match-start snapshot (entities, seed,
## map/mode, difficulty, personality, starting health, loadouts). The seed is
## stored as a string — JSON's float64 would silently round a uint64 seed.
func _start_replay_recording() -> void:
	replay = MatchReplayScript.new()
	var starting_health: Dictionary = {}
	var loadouts: Dictionary = {}
	for entity in entities:
		var entity_name := String(entity.display_name())
		starting_health[entity_name] = turn_manager.state.entity_max_health(entity_name)
		var weapon_names: Array = []
		for weapon in turn_manager.state.weapon_loadouts.get(entity_name, []):
			weapon_names.append(weapon.display_name)
		loadouts[entity_name] = weapon_names
	replay.begin({
		"entities": Array(turn_manager.state.entity_names),
		"seed": str(turn_manager.state.rng.get_seed()),
		"map_path": MatchSession.map_path,
		"mode_path": MatchSession.mode_path,
		"difficulty": ai_difficulty,
		"personality": MatchSession.ai_personality,
		"starting_health": starting_health,
		"loadouts": loadouts,
	})
	_replay_turn = -1


## S37: records the turn-start event pair (turn + positions) whenever the
## turn number changes; called from setup (turn 1) and per physics frame.
## Sampling happens right after the transition, before the new driver moves
## anything — positions are the turn-start state.
func _record_replay_turn() -> void:
	if replay == null or turn_manager == null:
		return
	var s = turn_manager.state
	if not s.started or s.turn_number == _replay_turn:
		return
	_replay_turn = s.turn_number
	replay.record(MatchReplayScript.TYPE_TURN, {
		"active": s.active_entity_name(),
		"wind": s.wind,
	}, s.turn_number)
	var positions: Dictionary = {}
	for entity in entities:
		positions[String(entity.display_name())] = entity.position
	replay.record(MatchReplayScript.TYPE_POSITIONS, positions, s.turn_number)


## S37: the winner is recorded at whichever path declares it (kill or mode
## tick); the log auto-saves once — only for matches running in the tree
## (headless tests record but never write files).
func _record_winner(winner_name: String) -> void:
	if replay == null:
		return
	if replay.winner() != "":
		return
	replay.record(MatchReplayScript.TYPE_WINNER, {"winner": winner_name},
			turn_manager.state.turn_number)
	if not is_inside_tree() or replay.meta.is_empty():
		return
	replay.save_replay(MatchReplayScript.default_path())


## S37: the shot event — shooter, weapon, power, aim angle, origin. The
## muzzle offset is presentation; the replay records the shooter's body
## position (a detached recorder falls back to local position — headless
## tooling; live matches always have in-tree mechs).
func _record_shot(mech, power: float) -> void:
	if replay == null:
		return
	var weapon = turn_manager.state.active_weapon(String(mech.display_name()))
	replay.record(MatchReplayScript.TYPE_SHOT, {
		"entity": String(mech.display_name()),
		"weapon": weapon.display_name if weapon != null else "",
		"power": power,
		"angle": mech.aim_angle,
		"origin": mech.global_position if mech.is_inside_tree() else mech.position,
	}, turn_manager.state.turn_number)


## S37: the blast and the carve it made (terrain records only when a carve
## actually applied — a no-terrain match has no terrain changes to replay).
func _record_impact(position: Vector3, stats: Dictionary) -> void:
	if replay == null:
		return
	replay.record(MatchReplayScript.TYPE_IMPACT, {
		"position": position,
		"radius": stats.get("explosion_radius", Ballistics.EXPLOSION_RADIUS),
	}, turn_manager.state.turn_number)


func _record_terrain(position: Vector3, radius: float) -> void:
	if replay == null:
		return
	replay.record(MatchReplayScript.TYPE_TERRAIN, {
		"position": position,
		"radius": radius,
	}, turn_manager.state.turn_number)


## S37: discrete ability activations (toggle/burst) and hold starts.
func _record_ability(mech, ability_name: String) -> void:
	if replay == null:
		return
	replay.record(MatchReplayScript.TYPE_ABILITY, {
		"entity": String(mech.display_name()),
		"ability": ability_name,
	}, turn_manager.state.turn_number)


## S22: materialize the map's hazards — zone data stays pure (ticked per
## frame), explosives become barrel props in the world.
func _setup_hazards() -> void:
	_zones.clear()
	_barrels.clear()
	if map_definition == null:
		return
	# Detached controllers (headless tests) have no scene to spawn props
	# into; hazard data itself still parses cleanly.
	var current_scene: Node = get_tree().current_scene if get_tree() != null else null
	for hazard in map_definition.hazards:
		if hazard == null:
			continue
		if hazard.kind == "zone":
			_zones.append({"region": hazard.region, "dps": hazard.damage_per_second})
			_spawn_zone_visual(hazard.region, current_scene)
		elif hazard.kind == "explosive":
			var barrel = BARREL_SCENE.instantiate()
			barrel.position = hazard.position
			barrel.explosion_radius = hazard.explosion_radius
			barrel.damage_max = hazard.damage_max
			barrel.knockback_force = hazard.knockback_force
			current_scene.add_child(barrel)
			_barrels.append(barrel)


## Translucent lava-colored slab over a zone region — readable from the
## side-on camera; real lava art is a later pass.
func _spawn_zone_visual(region: Rect2, parent: Node) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(region.size.x, region.size.y, 4.0)
	mesh_instance.mesh = box
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.25, 0.1, 0.55)
	mesh_instance.material_override = mat
	mesh_instance.position = Vector3(region.get_center().x, region.get_center().y, 0.0)
	parent.add_child(mesh_instance)


func _physics_process(delta: float) -> void:
	if entities.is_empty() or turn_manager == null:
		return
	# Match over (S15): freeze — intents zeroed, turns stopped, result shown.
	if turn_manager.state.match_result != &"":
		for mech in entities:
			_zero_intent(mech)
		return
	_tick_zones(delta)
	_tick_game_mode(delta)
	turn_manager.tick(delta)
	_record_replay_turn()
	var active: int = turn_manager.state.active_index
	for i in entities.size():
		var mech = entities[i]
		if i != active:
			_zero_intent(mech)
		elif i == player_index:
			_drive_player(mech, i, delta)
		else:
			_drive_ai(mech, i, delta)
	_consume_ai_fire()


func _zero_intent(mech) -> void:
	mech.move_axis = 0.0
	mech.want_jump = false
	mech.release_all_abilities()
	mech.want_thrust = false
	mech.aim_axis = 0.0
	mech.charge = 0.0
	# The anchor is a per-turn stance: it drops when your turn ends.
	mech.anchored = false


## S31 game mode evaluation: entity positions feed the mode's win condition;
## a met condition declares the winner through the normal path.
func _tick_game_mode(delta: float) -> void:
	var positions := {}
	for entity in entities:
		positions[String(entity.display_name())] = Vector2(
				entity.position.x, entity.position.y)
	var siege_down := false
	if turn_manager.state.game_mode != null 			and int(turn_manager.state.game_mode.win_condition) 					== GameModeScript.WinCondition.SIEGE:
		siege_down = _siege_target_down()
	var winner: String = turn_manager.state.tick_mode(
			delta, positions, siege_down)
	if winner != "":
		turn_manager.state.declare_winner(winner)
		_record_winner(winner)


func _siege_target_down() -> bool:
	if terrain == null:
		return false
	return terrain.is_structure_collapsed(turn_manager.state.game_mode.siege_structure)


## S22 zones: neutral damage-over-time on any mech body center inside them
## (they burn the AI exactly as hard as they burn you). Kills route through
## the normal declare_winner path.
func _tick_zones(delta: float) -> void:
	for zone in _zones:
		for mech in entities:
			var mech_name := String(mech.display_name())
			if turn_manager.state.entity_health(mech_name) <= 0.0:
				continue
			var damage: float = MapHazardScript.zone_damage(
					zone["region"], mech.position, zone["dps"], delta)
			if damage > 0.0:
				_apply_damage(mech, damage, "zone")


## The AI driver for one entity (S15/S16/S38/S47): lazily created per index,
## so a spectator match runs two independent state machines. A training mode
## (S47) swaps the competitive difficulty/personality for the demo profile.
func _ai_driver(index: int):
	if index < 0 or index >= _ai_drivers.size():
		return null
	var driver = _ai_drivers[index]
	if driver == null:
		driver = AIDriverScript.new()
		var training: Dictionary = AITrainingScript.profile_for(
				String(MatchSession.ai_mode))
		if not training.is_empty():
			driver.difficulty = training["difficulty"]
			driver.personality = training["weights"]
			driver.aerial = bool(training["aerial"])
		else:
			driver.difficulty = AIDifficultyScript.profile_for(ai_difficulty)
			driver.personality = AIPersonalityScript.profile_for(
					MatchSession.ai_personality)
		_ai_drivers[index] = driver
	return driver


## The active entity's AI driver, or null when the active entity is the
## player (or the match has not begun).
func _active_ai_driver():
	if turn_manager == null or not turn_manager.state.started:
		return null
	var active: int = turn_manager.state.active_index
	if active == player_index:
		return null
	return _ai_driver(active)


## The AI driver's per-tick update (S15/S16): the ai_driver state machine sets
## intent, the match layer consumes its fire request through the shared
## release path.
func _drive_ai(mech, index: int, delta: float) -> void:
	var driver = _ai_driver(index)
	if driver == null:
		return
	var enemies: Array = entities.filter(func(e): return e != mech)
	driver.update(mech, enemies, turn_manager.state, turn_manager, terrain, delta)


## Shared release path for every driver (player + AI): submit the FireAction
## and spawn the shell. Nobody else spawns projectiles.
func _release_fire(mech, index: int, power: float) -> void:
	var action = FireAction.new()
	action.power = power
	action.weapon_index = turn_manager.state.active_weapon_slot(
			String(mech.display_name()))
	if turn_manager.submit_action(action, index):
		_spawn_projectile(mech, power)
		_record_shot(mech, power)
		Fx.play("shot", mech.global_position)
	mech.charge = 0.0


## Hand-off from the AI driver (S38): the ACTIVE entity's driver asks for a
## release, the match layer fires. Nobody else spawns projectiles.
func _consume_ai_fire() -> void:
	var driver = _active_ai_driver()
	if driver == null or driver.fire_request < 0.0:
		return
	var power: float = driver.fire_request
	driver.fire_request = -1.0
	var index: int = turn_manager.state.active_index
	_release_fire(entities[index], index, power)


## S23: the generic ability loop — data-driven per chassis. Inputs, cooldowns,
## and resource costs are gated here; the mech applies the mechanics through
## apply_ability (toggle/burst) or hold/release (hold). Anchored mechs also
## bombard: their shots gain the siege bonus (see _spawn_projectile).
func _drive_abilities(mech, index: int, delta: float, in_move_phase: bool,
		may_move: bool) -> void:
	for ability in mech.abilities():
		if ability == null:
			continue
		var input: String = ability.input
		var ready: bool = mech.is_cooldown_ready(ability.ability_name)
		match ability.trigger:
			"toggle":
				if in_move_phase and InputLayer.is_action_just_pressed(input) and ready:
					_record_ability(mech, ability.ability_name)
					mech.apply_ability(ability)
					mech.start_cooldown(ability.ability_name, ability.cooldown)
			"burst":
				if in_move_phase and InputLayer.is_action_just_pressed(input) and ready \
						and (ability.airborne or mech.is_on_floor()):
					if ability.energy_cost > 0.0 \
							and not turn_manager.spend_energy(index, ability.energy_cost):
						continue
					_record_ability(mech, ability.ability_name)
					mech.apply_ability(ability)
					mech.start_cooldown(ability.ability_name, ability.cooldown)
					Fx.play("dash", mech.global_position)
			"hold":
				var gates: bool = in_move_phase and InputLayer.is_action_pressed(input) \
						and ready
				if gates and ability.ability_name == "wall_climb":
					gates = not mech.is_on_floor() \
							and (mech.is_on_wall() or mech.climbing)
				elif gates and ability.ability_name == "hover":
					gates = not mech.is_on_floor()
				if gates:
					var paid := true
					if ability.energy_per_second > 0.0:
						paid = turn_manager.spend_energy(index,
								ability.energy_per_second * delta)
					if paid and ability.ability_name == "hover":
						paid = turn_manager.spend_fuel(index,
								mech.fuel_burn() * ability.param * delta)
					if paid:
						if not _hold_state_active(mech, ability.ability_name):
							_record_ability(mech, ability.ability_name)
						mech.hold_ability(ability)
					else:
						mech.release_ability(ability)
				else:
					mech.release_ability(ability)


## S37: hold abilities gate every tick while held — the replay records only
## the transition into an active hold, keyed off the mechanic's state flag.
func _hold_state_active(mech, ability_name: String) -> bool:
	match ability_name:
		"wall_climb":
			return mech.climbing
		"hover":
			return mech.hovering
	return false


func _drive_player(mech, index: int, delta: float) -> void:
	mech.aim_axis = InputLayer.get_aim_axis()
	# Movement intents are move-phase only and stop when energy runs out.
	# Fire/end-turn stay available on an empty energy bar.
	var in_move_phase: bool = turn_manager.state.is_in_move_phase()
	var may_move: bool = turn_manager.state.can_move()
	# S23 abilities: data-driven per chassis — the loop handles inputs,
	# cooldowns, and energy/fuel costs; the mech applies the mechanics.
	_drive_abilities(mech, index, delta, in_move_phase, may_move)
	# An anchored Bastion plants: no walk, no jump — blast immunity is paid
	# for with total immobility (and its shots gain the siege bombardment).
	if mech.anchored:
		may_move = false
	mech.move_axis = InputLayer.get_move_axis() if may_move else 0.0
	# Requested distance (|axis| × max_speed × dt), never actual displacement —
	# a mech knocked back by a blast must not pay energy for it.
	if may_move:
		turn_manager.spend_movement(index, absf(mech.move_axis) * mech.max_speed() * delta)
	# Jump costs energy and is refused by the simulation when unaffordable.
	mech.want_jump = (may_move
			and InputLayer.is_action_just_pressed("jump")
			and mech.is_on_floor()
			and turn_manager.spend_jump(index))
	if mech.want_jump:
		Fx.play("jump", mech.global_position)
	# Jetpack (S09): hold jump while airborne to thrust. Fuel drains per tick
	# through the turn manager; a refused spend cuts thrust (empty tank).
	mech.want_thrust = (may_move
			and not mech.is_on_floor()
			and InputLayer.is_action_pressed("jump")
			and mech.can_thrust()
			and turn_manager.spend_fuel(index, mech.fuel_burn() * delta))

	if in_move_phase:
		if InputLayer.is_action_pressed("fire"):
			mech.charge = minf(mech.charge + delta / Balance.config.charge_time, 1.0)
		elif InputLayer.is_action_just_released("fire") and mech.charge > 0.0:
			_release_fire(mech, index, mech.charge)

		if InputLayer.is_action_just_pressed("cycle_weapon"):
			turn_manager.state.cycle_weapon(String(mech.display_name()))

		if InputLayer.is_action_just_pressed("end_turn"):
			turn_manager.submit_action(EndTurnAction.new(), index)


func _spawn_projectile(mech, power: float) -> void:
	var weapon = turn_manager.state.active_weapon(String(mech.display_name()))
	if weapon == null:
		return
	var modifier = mech.definition.weapon_modifier if mech.definition != null else null
	var stats: Dictionary = weapon.effective(modifier)
	# The signature system (S12): the mech's transformation layers its identity
	# onto the base weapon — stats and behavior (count/spread/homing).
	var transformation = modifier.transformation_for(weapon.display_name) \
			if modifier != null else null
	if transformation != null:
		stats = transformation.apply(stats)
	# Siege bombardment (S23): an anchored Bastion's shells hit harder —
	# the payoff for planting. Balance damage mult scales everything (S24).
	if mech.anchored:
		stats["damage_max"] = stats.get("damage_max", 0.0) * 1.3
	stats["damage_max"] = stats.get("damage_max", 0.0) * Balance.config.damage_mult
	var muzzle: Node3D = mech.get_node("Visual/AimPivot/Muzzle")
	mech.fire_feedback(power)
	var count: int = stats.get("projectile_count", 1)
	var spread: float = stats.get("spread_degrees", 0.0)
	var homing: float = stats.get("homing_strength", 0.0)
	var target := _nearest_enemy(mech)
	for i in count:
		var projectile = PROJECTILE_SCENE.instantiate()
		projectile.position = muzzle.global_position
		projectile.set_shooter(mech)
		projectile.gravity_mult = stats["gravity_mult"]
		projectile.bounces_left = stats["bounces"]
		projectile.bounciness = stats["bounciness"]
		projectile.max_lifetime = stats["lifetime"]
		projectile.wind_accel = Vector3(
				turn_manager.state.wind.x, turn_manager.state.wind.y, 0.0)
		projectile.match_gravity = Balance.config.gravity
		projectile.impact_stats = stats
		if homing > 0.0 and target != null:
			projectile.set_homing(target, homing)
		get_tree().current_scene.add_child(projectile)
		var angle: float = mech.aim_angle \
				+ ProjectileScript.spread_offset(i, count, spread)
		projectile.launch(Ballistics.launch_velocity(
				angle, mech.facing(), power, stats["speed_min"], stats["speed_max"]))
		projectile.exploded.connect(_on_projectile_exploded, CONNECT_ONE_SHOT)
		_pending_shells += 1
		_live_shells.append(projectile)


## Locked at launch: the guidance target (nearest opposing mech).
func _nearest_enemy(shooter) -> Node:
	var best: Node = null
	var best_dist := INF
	for entity in entities:
		if entity == shooter:
			continue
		var dist: float = entity.global_position.distance_to(shooter.global_position)
		if dist < best_dist:
			best_dist = dist
			best = entity
	return best


func _on_projectile_exploded(position: Vector3, stats: Dictionary) -> void:
	_pending_shells -= 1
	_prune_dead_shells()
	var is_final := _pending_shells <= 0
	_resolve_impact.call_deferred(position, stats, is_final)


## Drops freed shells from the tracking list (multiline lambdas inside
## filter() calls parse unreliably — plain loop instead).
func _prune_dead_shells() -> void:
	var i := _live_shells.size() - 1
	while i >= 0:
		if not is_instance_valid(_live_shells[i]):
			_live_shells.remove_at(i)
		i -= 1


## Runs deferred: the explosion signal arrives while the physics space is
## locked, and the sphere query below needs it unlocked.
func _resolve_impact(position: Vector3, stats: Dictionary, is_final: bool) -> void:
	var fx = EXPLOSION_SCENE.instantiate()
	fx.blast_radius = stats.get("explosion_radius", Ballistics.EXPLOSION_RADIUS)
	get_tree().current_scene.add_child(fx)
	fx.global_position = position
	# S27 impact hold / S45 shake: presentation reads this for the camera.
	last_impact = {"pos": position, "at": Time.get_ticks_msec(),
			"radius": stats.get("explosion_radius", Ballistics.EXPLOSION_RADIUS)}
	_record_impact(position, stats)
	Fx.play("explosion", position)

	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = stats.get("knockback_radius", Knockback.KNOCKBACK_RADIUS)
	params.shape = sphere
	params.transform = Transform3D(Basis(), position)
	params.collide_with_bodies = true
	# One query serves damage AND knockback: the blast pushes farther than it
	# hurts, and each module zeroes itself past its own radius.
	var hits := get_viewport().world_3d.direct_space_state.intersect_shape(params, 16)
	var barrels_to_detonate: Array = []
	for hit in hits:
		var collider = hit.get("collider")
		if collider is Node and collider.is_in_group("mech"):
			var dist: float = (collider.global_position - position).length()
			var damage: float = Ballistics.damage_falloff(dist,
					stats.get("explosion_radius", Ballistics.EXPLOSION_RADIUS),
					stats.get("damage_max", Ballistics.MAX_DAMAGE),
					stats.get("direct_hit_radius", Ballistics.DIRECT_HIT_RADIUS))
			if damage > 0.0:
				_apply_damage(collider, damage)
			var impulse: Vector3 = Knockback.impulse(
					collider.global_position, position,
					collider.is_on_floor(), collider.mass, collider.anchored,
					stats.get("knockback_force", Knockback.KNOCKBACK_FORCE)
							* Balance.config.knockback_mult,
					stats.get("knockback_radius", Knockback.KNOCKBACK_RADIUS),
					Balance.config.ground_absorption)
			if impulse != Vector3.ZERO:
				# Physics owns what the impulse becomes (guide §10): arcs,
				# terrain, falling — the next move_and_slide integrates it.
				collider.velocity += impulse
		# S22: blasts reach explosive barrels — collected here, detonated
		# after the loop (each detonates exactly once, chains included).
		if collider is Node and collider.is_in_group("hazard_object") \
				and not collider.detonated:
			collider.detonated = true
			barrels_to_detonate.append(collider)
	for barrel in barrels_to_detonate:
		_detonate_barrel(barrel)

	if terrain != null:
		# Crater size scales with the weapon's terrain damage (S11: grenades
		# dig, energy shots scorch; S12 transformations layer on top).
		var carve: float = stats.get("explosion_radius", Ballistics.EXPLOSION_RADIUS) \
				* stats.get("terrain_damage_mult", 1.0)
		terrain.apply_explosion(position, carve)
		_record_terrain(position, carve)

	# Multi-shot (S12): every submunition resolves independently; the turn
	# passes only after the LAST shell dies.
	if is_final:
		turn_manager.finish_resolution()


## S27 camera focus: the live shell while one flies, else the active mech.
func camera_focus_node() -> Node3D:
	_prune_dead_shells()
	if _live_shells.size() > 0:
		return _live_shells[0]
	var active: int = turn_manager.state.active_index 			if turn_manager.state.started else -1
	if active >= 0 and active < entities.size():
		return entities[active]
	return null


## S22: a barrel's own blast — same FX/damage/knockback pipeline as shells
## (its stats come from the map's hazard data), chaining into other barrels.
## Each barrel detonates exactly once; recursion is bounded by barrel count.
func _detonate_barrel(barrel) -> void:
	var position: Vector3 = barrel.global_position
	var radius: float = barrel.explosion_radius
	var fx = EXPLOSION_SCENE.instantiate()
	fx.blast_radius = radius
	get_tree().current_scene.add_child(fx)
	fx.global_position = position
	last_impact = {"pos": position, "at": Time.get_ticks_msec(), "radius": radius}
	Fx.play("explosion", position)

	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	params.shape = sphere
	params.transform = Transform3D(Basis(), position)
	params.collide_with_bodies = true
	var hits := get_viewport().world_3d.direct_space_state.intersect_shape(params, 16)
	var chained: Array = []
	for hit in hits:
		var collider = hit.get("collider")
		if collider is Node and collider.is_in_group("mech"):
			var dist: float = (collider.global_position - position).length()
			var damage: float = Ballistics.damage_falloff(dist, radius,
					barrel.damage_max * Balance.config.damage_mult,
					Ballistics.DIRECT_HIT_RADIUS)
			if damage > 0.0:
				_apply_damage(collider, damage, "barrel")
			var impulse: Vector3 = Knockback.impulse(
					collider.global_position, position,
					collider.is_on_floor(), collider.mass, collider.anchored,
					barrel.knockback_force * Balance.config.knockback_mult,
					radius, Balance.config.ground_absorption)
			if impulse != Vector3.ZERO:
				collider.velocity += impulse
		elif collider is Node and collider.is_in_group("hazard_object") \
				and collider != barrel and not collider.detonated:
			collider.detonated = true
			chained.append(collider)
	_barrels.erase(barrel)
	barrel.queue_free()
	for chained_barrel in chained:
		_detonate_barrel(chained_barrel)


## MatchState.mech_health is the source of truth; the mech node gets a mirror.
## `source` labels the replay event (shot / zone / barrel).
func _apply_damage(mech: Node, amount: float, source := "shot") -> void:
	var entity_name := String(mech.display_name())
	var applied: float = amount * mech.damage_taken_mult()
	var new_health: float = turn_manager.state.apply_damage(entity_name, applied)
	mech.sync_health(new_health)
	mech.damage_feedback()
	if source != "zone":
		Fx.play("hit", mech.global_position)
	if replay != null:
		replay.record(MatchReplayScript.TYPE_DAMAGE, {
			"entity": entity_name,
			"amount": applied,
			"source": source,
			"health_after": new_health,
		}, turn_manager.state.turn_number)
	# Minimal victory rule (S15): a chassis at zero health ends the match —
	# the survivor takes the result. Full match flow arrives in S20.
	if new_health <= 0.0:
		for other_name in turn_manager.state.entity_names:
			if other_name != entity_name:
				turn_manager.state.declare_winner(other_name)
				_record_winner(other_name)


func status_line() -> String:
	if turn_manager == null or not turn_manager.state.started:
		return "match not started"
	# Match result (S15) takes over the line when the match ends.
	if turn_manager.state.match_result != &"":
		return String(turn_manager.state.match_result)
	var s = turn_manager.state
	if s.is_resolving():
		return "turn %d | %s | resolving" % [s.turn_number, s.active_entity_name()]
	return "turn %d | %s | energy %.0f | timer %.1fs | wind %s %.1f" % [
		s.turn_number, s.active_entity_name(), s.movement_energy_left,
		s.turn_time_left, wind_arrow(s.wind), s.wind.length(),
	]


## 8-way compass arrow for the wind vector (screen: +x right, +y up).
func wind_arrow(wind: Vector2) -> String:
	if wind.length() < 0.05:
		return "·"
	const ARROWS := ["→", "↗", "↑", "↖", "←", "↙", "↓", "↘"]
	return ARROWS[wrapi(roundi(wind.angle() / (TAU / 8.0)), 0, 8)]
