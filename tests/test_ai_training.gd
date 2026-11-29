extends "res://tests/test_base.gd"
## S47 beginner AI / training: three demo opponents (one mechanic each) as
## pure profiles, the driver's aerial traversal (ledge jump + jetpack thrust
## paid through the turn manager), and the menu cycle. The jump branch needs
## physics (is_on_floor) — its decision math is pure, and the thrust branch
## is exercised detached.

const AITraining := preload("res://scripts/ai/ai_training.gd")
const MATCH_CONTROLLER := "res://scripts/match/match_controller.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const VULCAN := "res://data/mechs/vulcan.tres"
const STANDARD := "res://data/mechs/standard_mech.tres"
const GRID := "res://scripts/terrain/terrain_grid.gd"
const MECH_SELECT := "res://scenes/menus/mech_select.tscn"
const SESSION := "res://scripts/core/match_session.gd"
const EPS := 0.0001

const S18_KEYS: Array = ["angles", "powers", "aim_noise_deg", "positioning",
		"positioning_step", "terrain_aware", "uses_anchor"]
const S36_KEYS: Array = ["shot_weight", "position_weight", "terrain_weight",
		"knockback_weight", "walk_cost_weight"]


func test_three_demo_profiles_exist() -> void:
	for mode in ["Movement", "Terrain", "Jetpack"]:
		assert_true(not AITraining.profile_for(mode).is_empty(),
				"%s demo exists" % mode)
	assert_true(AITraining.profile_for("").is_empty(), "empty mode = competitive")
	assert_true(AITraining.profile_for("Nope").is_empty(), "unknown mode = competitive")


func test_profiles_carry_full_driver_shapes() -> void:
	for mode in ["Movement", "Terrain", "Jetpack"]:
		var profile: Dictionary = AITraining.profile_for(mode)
		for key in S18_KEYS:
			assert_true(profile["difficulty"].has(key),
					"%s difficulty carries %s" % [mode, key])
		for key in S36_KEYS:
			assert_true(profile["weights"].has(key),
					"%s weights carry %s" % [mode, key])
		# Demos are predictable: no aim noise.
		assert_almost_equal(float(profile["difficulty"]["aim_noise_deg"]), 0.0,
				EPS, "%s aims true" % mode)


func test_demo_chassis_fits_the_mechanic() -> void:
	var movement: Resource = load(String(AITraining.profile_for("Movement")["chassis"]))
	assert_true(movement.dash_speed > 0.0, "the movement demo is the dasher")
	var terrain: Resource = load(String(AITraining.profile_for("Terrain")["chassis"]))
	var ability_names: Array = []
	for ability in terrain.abilities:
		ability_names.append(ability.ability_name)
	assert_true("anchor" in ability_names,
			"the terrain demo plants (siege identity)")
	assert_true(terrain.max_health > 120.0, "the terrain demo tanks the lesson")
	var jetpack: Resource = load(String(AITraining.profile_for("Jetpack")["chassis"]))
	assert_true(float(jetpack.jetpack_fuel) > 0.0, "the jetpack demo has fuel")


func test_mode_cycle_round_trip() -> void:
	assert_equal(AITraining.next_mode(""), "Movement", "OFF → Movement")
	assert_equal(AITraining.next_mode("Movement"), "Terrain", "Movement → Terrain")
	assert_equal(AITraining.next_mode("Terrain"), "Jetpack", "Terrain → Jetpack")
	assert_equal(AITraining.next_mode("Jetpack"), "", "Jetpack → OFF")
	assert_equal(AITraining.next_mode("Nope"), "", "unknown resets to OFF")


func test_ledge_jump_decision_math() -> void:
	var driver = load("res://scripts/ai/ai_driver.gd")
	assert_true(driver.wants_ledge_jump(0.0, 1.2), "a 1.2m ledge needs the jetpack")
	assert_true(not driver.wants_ledge_jump(0.0, 1.19), "a step is walkable")
	assert_true(driver.wants_ledge_jump(2.0, 3.5), "climbs measure relatively")
	assert_true(not driver.wants_ledge_jump(0.0, NAN), "no surface ahead → walk on")
	assert_true(not driver.wants_ledge_jump(NAN, 3.0), "no surface here → walk on")


func _controller_with_training(mode: String) -> Node:
	var player: Node = load(MECH).instantiate()
	_add_cleanup(player)
	player.definition = load(VULCAN)
	var dummy: Node = load(MECH).instantiate()
	_add_cleanup(dummy)
	dummy.definition = load(STANDARD)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	MatchSession.ai_mode = mode
	controller.setup([player, dummy])
	return controller


func test_training_driver_swaps_profile_and_flies_aerial() -> void:
	var controller: Node = _controller_with_training("Jetpack")
	var driver = controller._ai_driver(0)
	assert_true(driver != null, "training driver created")
	assert_true(bool(driver.aerial), "the jetpack demo flies")
	assert_almost_equal(float(driver.personality["position_weight"]), 2.2, EPS,
			"profile weights override personality")
	# The thrust branch: mid-flight (detached mechs are always airborne),
	# thrusting burns fuel through the turn manager — the player's rules.
	var grid = load(GRID).new()
	grid.create(240, 48, 0.25, -30.0, 8.0)
	grid.fill_ground(0.0, -4.0)
	var mech: Node = controller.entities[0]
	var state = controller.turn_manager.state
	var fuel_before: float = state.entity_fuel(String(mech.display_name()))
	driver._thrusting = true
	mech.move_axis = 1.0
	driver._aerial_traversal(mech, grid, controller.turn_manager, 1.0 / 60.0)
	assert_true(bool(mech.want_thrust), "thrust intent set")
	assert_true(state.entity_fuel(String(mech.display_name())) < fuel_before,
			"fuel paid through the turn manager")
	MatchSession.ai_mode = ""


func test_competitive_mode_unchanged_when_training_off() -> void:
	var controller: Node = _controller_with_training("")
	var driver = controller._ai_driver(0)
	assert_true(not bool(driver.aerial), "competitive AI never flies")
	assert_equal(String(driver.difficulty["name"]), "Hard",
			"the chosen difficulty still applies")
	assert_almost_equal(float(driver.personality["knockback_weight"]), 2.0, EPS,
			"the chosen personality still applies")
	MatchSession.ai_mode = ""


func test_menu_training_button_cycles() -> void:
	var select: Node = load(MECH_SELECT).instantiate()
	assert_true(select.get_node_or_null("%TrainingButton") is Button,
			"mech select has the training cycle")
	MatchSession.ai_mode = ""
	select._on_training()
	assert_equal(String(MatchSession.ai_mode), "Movement", "cycle starts")
	assert_true(String(select.get_node("%TrainingButton").text).contains("MOVEMENT"),
			"button names the demo")
	select._on_training()
	assert_equal(String(MatchSession.ai_mode), "Terrain", "second mode")
	select._on_training()
	assert_equal(String(MatchSession.ai_mode), "Jetpack", "third mode")
	select._on_training()
	assert_equal(String(MatchSession.ai_mode), "", "cycle returns to OFF")
	assert_true(String(select.get_node("%TrainingButton").text).contains("OFF"),
			"button shows OFF")
	select.free()


func test_session_training_defaults_off() -> void:
	var session = load(SESSION).new()
	_add_cleanup(session)
	assert_equal(String(session.ai_mode), "", "training defaults to competitive")
