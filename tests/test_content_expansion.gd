extends "res://tests/test_base.gd"
## S43 content expansion: the roadmap thesis is that new mechs, weapons,
## and maps join through DATA — the engine interprets them without custom
## code. This suite validates every new resource's integrity (loads, stat
## sanity, invariants) and the registration points (weapon pool, select
## scans), plus the airborne burst-gating schema the expansion exposed.

const MATCH_CONTROLLER := "res://scripts/match/match_controller.gd"
const MECH_SELECT := "res://scripts/ui/mech_select.gd"
const MAP_SELECT := "res://scripts/ui/map_select.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const ABILITY := "res://scripts/mechs/mech_ability.gd"
const BALLISTICS := "res://scripts/combat/ballistics.gd"
const MAPS := "res://scripts/terrain/map_definition.gd"
const GRID := "res://scripts/terrain/terrain_grid.gd"
const VULCAN := "res://data/mechs/vulcan.tres"
const STANDARD := "res://data/mechs/standard_mech.tres"
const MORTAR := "res://data/weapons/mortar.tres"
const RICOCHET := "res://data/weapons/ricochet.tres"
const SHREDDER := "res://data/weapons/transformations/shredder_shell.tres"
const MESA := "res://data/maps/broken_mesa.tres"
const SPIRE := "res://data/maps/spire_approach.tres"
const EPS := 0.0001


func test_new_weapons_load_with_sane_stats() -> void:
	for path in [MORTAR, RICOCHET]:
		var w: Resource = load(path)
		assert_true(w != null, "%s loads" % path.get_file())
		assert_true(w.speed_min < w.speed_max, "%s speed range ordered" % path.get_file())
		assert_true(w.damage_max > 0.0, "%s deals damage" % path.get_file())
		assert_true(w.explosion_radius > 0.0, "%s has a blast" % path.get_file())
		assert_true(w.lifetime > 0.0, "%s has a lifetime" % path.get_file())
	var mortar: Resource = load(MORTAR)
	var ricochet: Resource = load(RICOCHET)
	# Mortar is the heavy lob: big blast, deep dig, falling arc.
	assert_true(mortar.gravity_mult > 1.2, "mortar arcs heavy")
	assert_true(mortar.explosion_radius > 3.0, "mortar blasts wide")
	assert_true(mortar.terrain_damage_mult > 1.4, "mortar digs deep")
	# Ricochet is the bouncing shell: real bounces, flatter arc.
	assert_true(ricochet.bounces >= 2, "ricochet bounces twice")
	assert_true(ricochet.bounciness > 0.5, "ricochet keeps energy")
	assert_true(ricochet.gravity_mult < 1.0, "ricochet flies flat")


func test_new_weapons_fly_and_land() -> void:
	var modifier = load("res://scripts/weapons/weapon_modifier.gd").new()
	for path in [MORTAR, RICOCHET]:
		var stats: Dictionary = load(path).effective(modifier)
		var vel: Vector3 = load(BALLISTICS).launch_velocity(
				45.0, 1.0, 1.0, stats["speed_min"], stats["speed_max"])
		var flight: Dictionary = load(BALLISTICS).simulate_flight(
				Vector3(0, 1, 0), vel, Vector2.ZERO, 1.0 / 60.0, 0.0, 30.0)
		var impact: Vector3 = flight["position"]
		assert_true(not is_nan(impact.x) and not is_nan(impact.y),
				"%s flight is numerically sane" % path.get_file())
		assert_true(impact.x > 1.0, "%s carries forward" % path.get_file())


func test_shredder_transformation_binds_to_ricochet() -> void:
	var tf: Resource = load(SHREDDER)
	assert_equal(tf.base_weapon, "Ricochet", "binds to the ricochet")
	assert_true(tf.projectile_count > 1, "the first non-rocket multi-shot")
	var modifier = load("res://scripts/weapons/weapon_modifier.gd").new()
	modifier.transformations = [tf]
	# Transformations layer onto effective() through transformation_for (S12).
	var stats: Dictionary = load(RICOCHET).effective(modifier)
	var transformation = modifier.transformation_for(load(RICOCHET).display_name)
	assert_true(transformation != null, "modifier finds the ricochet binding")
	stats = transformation.apply(stats)
	assert_equal(stats.get("projectile_count", 1), 2, "count applied")


func test_vulcan_loads_as_a_glass_cannon() -> void:
	var def: Resource = load(VULCAN)
	assert_true(def != null, "vulcan loads")
	assert_true(def.max_health < load(STANDARD).max_health,
			"frail: less health than the Standard")
	assert_true(def.max_speed > load(STANDARD).max_speed, "faster than Standard")
	assert_true(def.jetpack_fuel > 0.0, "short jetpack")
	var names: Array = []
	for ability in def.abilities:
		names.append(ability.ability_name)
	assert_true("dash" in names and "air_dash" in names,
			"assault mobility: dash + air dash")
	# Narrowed signature loadout: both weapons resolve.
	assert_equal(def.weapons.size(), 2, "signature loadout is narrow")
	for weapon in def.weapons:
		assert_true(weapon != null, "loadout weapon loads")


func test_vulcan_integrates_with_matchstate() -> void:
	var mech: Node = load(MECH).instantiate()
	_add_cleanup(mech)
	mech.definition = load(VULCAN)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller.setup([mech])
	var loadout: Array = controller.turn_manager.state.weapon_loadouts[
			String(mech.display_name())]
	assert_equal(loadout.size(), 2, "narrowed loadout wins over the pool")
	assert_equal(loadout[0].display_name, "Rocket", "rocket first")
	assert_equal(loadout[1].display_name, "Ricochet", "ricochet second")
	# The modifier's transformation binds through the loadout (S12 path).
	var stats: Dictionary = loadout[1].effective(
			mech.definition.weapon_modifier)
	var transformation = mech.definition.weapon_modifier.transformation_for(
			loadout[1].display_name)
	assert_true(transformation != null, "vulcan carries the shredder binding")
	stats = transformation.apply(stats)
	assert_equal(stats.get("projectile_count", 1), 2, "shredder shells split")


func test_universal_pool_now_has_five_weapons() -> void:
	var pool: Array = load(MATCH_CONTROLLER).DEFAULT_WEAPONS
	assert_equal(pool.size(), 5, "rocket, grenade, mortar, ricochet, energy")
	for weapon in pool:
		assert_true(weapon != null, "pool weapon loads")
	# A default-pool chassis (Standard) equips all five in order.
	var mech: Node = load(MECH).instantiate()
	_add_cleanup(mech)
	mech.definition = load(STANDARD)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller.setup([mech])
	var loadout: Array = controller.turn_manager.state.weapon_loadouts[
			String(mech.display_name())]
	assert_equal(loadout.size(), 5, "universal chassis carries the full pool")
	assert_equal(loadout[0].display_name, "Rocket", "starter weapon first")
	assert_equal(loadout[2].display_name, "Mortar", "heavy weapon mid")
	assert_equal(loadout[3].display_name, "Ricochet", "bouncer after heavy")


func test_burst_abilities_declare_airborne() -> void:
	# S43 engine fix: the burst gate reads ability.airborne — the field must
	# exist on the schema and the air abilities must declare it.
	var ability: Resource = load(ABILITY).new()
	assert_true(ability.airborne == false, "ground abilities default to false")
	var wraith: Resource = load("res://data/mechs/wraith.tres")
	for ability_def in wraith.abilities:
		if ability_def.ability_name == "air_dash":
			assert_true(ability_def.airborne == true,
					"wraith air dash fires only airborne")
	var vulcan: Resource = load(VULCAN)
	for ability_def in vulcan.abilities:
		if ability_def.ability_name == "air_dash":
			assert_true(ability_def.airborne == true,
					"vulcan air dash fires only airborne")


func test_new_maps_load_and_build() -> void:
	for path in [MESA, SPIRE]:
		var map: Resource = load(path)
		assert_true(map != null, "%s loads" % path.get_file())
		var g = load(MAPS).build_onto_new_grid(map)
		assert_true(g != null and g.cell_solid_count() > 100,
				"%s builds real terrain" % path.get_file())


func test_new_maps_have_stable_spawns_on_solid_ground() -> void:
	for path in [MESA, SPIRE]:
		var map: Resource = load(path)
		var g = load(MAPS).build_onto_new_grid(map)
		assert_true(map.spawn_points.size() >= 2, "%s has two spawns" % path.get_file())
		for spawn in map.spawn_points:
			assert_true(not is_nan(g.query_surface_y(spawn.x)),
					"%s spawn column has ground" % path.get_file())


func test_new_maps_declare_objectives_for_supported_modes() -> void:
	# Every supported mode's requirements must be present as map data —
	# a mode whose objectives the map lacks degrades to Elimination.
	for path in [MESA, SPIRE]:
		var map: Resource = load(path)
		assert_true(map.supported_modes.size() >= 4,
				"%s supports most modes" % path.get_file())
		var kinds: Array = []
		var checkpoint_orders: Array = []
		var siege_structures: Array = []
		for objective in map.objectives:
			kinds.append(objective.kind)
			if objective.kind == "checkpoint":
				checkpoint_orders.append(objective.order)
			elif objective.kind == "siege_target":
				siege_structures.append(objective.structure_name)
		assert_true("control_zone" in kinds, "%s has a control point" % path.get_file())
		checkpoint_orders.sort()
		assert_true(checkpoint_orders.size() >= 3
				and checkpoint_orders[0] == 0,
				"%s race starts at order 0" % path.get_file())
		assert_true(siege_structures.size() >= 1,
				"%s has a siege target" % path.get_file())
		# The siege target must bind to a real collapsible structure.
		var structure_names: Array = []
		for structure in map.structures:
			assert_true(structure.anchors.size() > 0,
					"%s structure %s has anchors" % [path.get_file(),
							structure.structure_name])
			structure_names.append(structure.structure_name)
		for structure_name in siege_structures:
			assert_true(structure_name in structure_names,
					"%s siege binds to a real structure" % path.get_file())


func test_new_maps_key_features_stand() -> void:
	var mesa = load(MAPS).build_onto_new_grid(load(MESA))
	assert_true(mesa.is_solid_world(Vector2(-18, 2.0)), "west mesa stands")
	assert_true(mesa.is_solid_world(Vector2(22, 2.0)), "east mesa stands")
	assert_true(not mesa.is_solid_world(Vector2(-8, -0.5)),
			"midfield crater is pre-blasted")
	assert_true(mesa.is_solid_world(Vector2(4.75, 1.0)), "arch column stands")
	assert_true(mesa.is_solid_world(Vector2(6, 2.75)), "arch deck spans")
	var spire = load(MAPS).build_onto_new_grid(load(SPIRE))
	assert_true(spire.is_solid_world(Vector2(0, 5.0)), "the spire stands tall")
	assert_true(spire.is_solid_world(Vector2(-22, 2.25)), "the perch deck stands")
	assert_true(spire.is_solid_world(Vector2(12, 1.0)), "east butte stands")


func test_select_screens_scan_the_data_folder() -> void:
	var chassis: PackedStringArray = load(MECH_SELECT).chassis_paths()
	assert_equal(chassis.size(), 5, "five chassis discovered")
	assert_true("res://data/mechs/vulcan.tres" in chassis, "vulcan discovered")
	var modifiers_leaked := false
	for path in chassis:
		if String(path).contains("modifier"):
			modifiers_leaked = true
	assert_true(not modifiers_leaked, "modifiers are filtered from the roster")
	var maps: PackedStringArray = load(MAP_SELECT).map_paths()
	assert_equal(maps.size(), 5, "five battlefields discovered")
	assert_true("res://data/maps/broken_mesa.tres" in maps, "mesa discovered")
	assert_true("res://data/maps/spire_approach.tres" in maps, "spire discovered")


func test_new_maps_wind_caps_and_bounds() -> void:
	var mesa: Resource = load(MESA)
	var spire: Resource = load(SPIRE)
	assert_true(mesa.wind_max > 5.0, "mesa is the windy map")
	assert_true(spire.wind_max < 5.0, "spire is the precision map")
	for map in [mesa, spire]:
		assert_true(map.bounds_min_x >= -27.0 and map.bounds_max_x <= 27.0,
				"%s bounds inside the grid" % map.display_name)
		for hazard in map.hazards:
			if hazard.kind == "zone":
				assert_true(hazard.region.position.x >= -30.0
						and hazard.region.end.x <= 30.0,
						"%s zone inside the world" % map.display_name)


func test_every_supported_mode_resolves_to_named_data() -> void:
	# mode_select derives "res://data/modes/<mode>.tres" from each map's
	# supported_modes (S31) — every derivation must resolve to a real mode
	# with a mode_name. Regression: the button label read the nonexistent
	# `display_name`, rendering blank mode buttons since S31.
	for map_path in load(MAP_SELECT).map_paths():
		var map: Resource = load(map_path)
		for mode_name in map.supported_modes:
			var mode_path := "res://data/modes/%s.tres" \
					% String(mode_name).to_lower().replace(" ", "_")
			assert_true(ResourceLoader.exists(mode_path),
					"%s: mode %s has data" % [map_path.get_file(), mode_name])
			var mode: Resource = load(mode_path)
			assert_true(String(mode.mode_name) != "",
					"%s: mode %s is named" % [map_path.get_file(), mode_name])
