extends "res://tests/test_base.gd"
## S46 tutorial: the eight roadmap lessons as a pure step machine over
## observed facts (thresholds tested here), the hidden tutorial map (real
## geometry, never in the roster), the tutorial balance injection (long
## turns, zero wind), and the dummy-turn skip pattern.

const TUTORIAL_SCRIPT := "res://scripts/match/tutorial_script.gd"
const TUTORIAL_SCENE := "res://scenes/main/tutorial.tscn"
const TUTORIAL_MAP := "res://data/maps/tutorial.tres"
const MAPS := "res://scripts/terrain/map_definition.gd"
const MAP_SELECT := "res://scripts/ui/map_select.gd"
const BALANCE := "res://scripts/core/balance_config.gd"
const MATCH_CONTROLLER := "res://scripts/match/match_controller.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"
const VULCAN := "res://data/mechs/vulcan.tres"
const STANDARD := "res://data/mechs/standard_mech.tres"
const END_TURN := "res://scripts/match/action_end_turn.gd"
const EPS := 0.0001


func test_eight_steps_in_roadmap_order() -> void:
	var script = load(TUTORIAL_SCRIPT)
	assert_equal(script.step_count(), 8, "the roadmap's eight lessons")
	var ids: Array = []
	for i in script.step_count():
		var title: String = script.step_title(i)
		var prompt: String = script.step_prompt(i)
		assert_true(title != "" and prompt != "", "lesson %d has text" % i)
		ids.append(title)
	# The roadmap order: move, aim, fire, terrain, mobility, ability,
	# knockback, positioning.
	assert_true(String(ids[0]).contains("MOVE"), "lesson 1 moves")
	assert_true(String(ids[1]).contains("AIM"), "lesson 2 aims")
	assert_true(String(ids[2]).contains("FIRE"), "lesson 3 fires")
	assert_true(String(ids[3]).contains("TERRAIN"), "lesson 4 carves")
	assert_true(String(ids[4]).contains("MOBILITY"), "lesson 5 uses mobility")
	assert_true(String(ids[5]).contains("ABILITY"), "lesson 6 uses an ability")
	assert_true(String(ids[6]).contains("KNOCKBACK"), "lesson 7 shoves")
	assert_true(String(ids[7]).contains("POSITION"), "lesson 8 positions")


func test_step_evaluation_thresholds() -> void:
	var script = load(TUTORIAL_SCRIPT)
	# Nothing observed: lesson 1 (move) is first.
	assert_equal(script.first_incomplete({}), 0, "start at MOVE")
	# A nudge short of the threshold does not complete the lesson.
	assert_equal(script.first_incomplete({"move_delta_m": 2.9}), 0,
			"2.9m is not enough movement")
	assert_equal(script.first_incomplete({"move_delta_m": 3.0}), 1,
			"3m completes MOVE")
	assert_equal(script.first_incomplete({"move_delta_m": 5.0, "aim_delta_deg": 7.9}),
			1, "7.9° is not enough aim")
	var almost := {"move_delta_m": 5.0, "aim_delta_deg": 10.0, "shot_fired": true,
			"carved_events": 1, "fuel_spent": 1.0, "dash_used": true,
			"dummy_displacement_m": 1.4}
	assert_equal(script.first_incomplete(almost), 6, "1.4m is not enough shove")
	almost["dummy_displacement_m"] = 1.5
	assert_equal(script.first_incomplete(almost), 7, "1.5m shove completes")
	almost["in_position_zone"] = true
	assert_equal(script.first_incomplete(almost), 8, "all lessons complete")


func test_knockback_lesson_carries_the_message() -> void:
	# The roadmap's demonstration line shows up in the completion text.
	assert_true(String(load(TUTORIAL_SCRIPT).FINAL_LINE)
			.contains("don't always need to shoot the enemy"),
			"the lesson lands: shoot the ground, not the enemy")


func test_tutorial_balance_long_turns_zero_wind() -> void:
	var cfg: Resource = load(TUTORIAL_SCRIPT).tutorial_balance(load(BALANCE).new())
	assert_almost_equal(float(cfg.turn_time), 60.0, EPS, "long lesson turns")
	assert_almost_equal(float(cfg.wind_max), 0.0, EPS, "zero wind")
	# Everything else stays at the shipped defaults.
	assert_almost_equal(float(cfg.gravity), 30.0, EPS, "gravity untouched")
	assert_almost_equal(float(cfg.energy_per_turn), 100.0, EPS,
			"energy untouched")


func test_tutorial_map_builds_and_stays_hidden() -> void:
	var map: Resource = load(TUTORIAL_MAP)
	assert_true(map != null and bool(map.hidden), "tutorial map is hidden")
	var g = load(MAPS).build_onto_new_grid(map)
	assert_true(g.is_solid_world(Vector2(0, -0.5)), "ground stands")
	assert_true(g.is_solid_world(Vector2(6.5, 1.0)), "the carve-target wall stands")
	assert_true(g.is_solid_world(Vector2(16, 1.0)), "the positioning ledge stands")
	# Both spawns have ground under their columns.
	for spawn in map.spawn_points:
		assert_true(not is_nan(g.query_surface_y(spawn.x)),
				"spawn column has ground")
	# And the roster scan never surfaces it.
	var maps: PackedStringArray = load(MAP_SELECT).map_paths()
	assert_equal(maps.size(), 5, "roster still ships five maps")
	assert_true(not ("res://data/maps/tutorial.tres" in maps),
			"tutorial hidden from map select")


func test_tutorial_controller_zero_wind_and_slow_pace() -> void:
	var player: Node = load(MECH).instantiate()
	_add_cleanup(player)
	player.definition = load(VULCAN)
	var dummy: Node = load(MECH).instantiate()
	_add_cleanup(dummy)
	dummy.definition = load(STANDARD)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller._balance_test_cfg = load(TUTORIAL_SCRIPT).tutorial_balance(
			load(BALANCE).new())
	# The scene wires the tutorial map too — S21 map wind rules win over the
	# balance table at setup, and the map is where zero wind lives.
	controller.map_definition = load(TUTORIAL_MAP)
	controller.setup([player, dummy])
	assert_almost_equal(float(controller.turn_manager.turn_time), 60.0, EPS,
			"injection drives the turn clock")
	assert_almost_equal(float(controller.turn_manager.state.wind_max), 0.0, EPS,
			"the tutorial map caps the wind")
	controller.turn_manager.state.roll_wind()
	assert_true(controller.turn_manager.state.wind.length() < EPS,
			"rolled wind is zero on the tutorial")
	assert_true(String(player.display_name()).contains("Vulcan"),
			"the student drives the Vulcan")
	var loadout: Array = controller.turn_manager.state.weapon_loadouts[
			String(player.display_name())]
	assert_equal(loadout.size(), 2, "vulcan's signature loadout")


func test_dummy_turn_skips_through_the_action_system() -> void:
	var player: Node = load(MECH).instantiate()
	_add_cleanup(player)
	player.definition = load(VULCAN)
	var dummy: Node = load(MECH).instantiate()
	_add_cleanup(dummy)
	dummy.definition = load(STANDARD)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller.setup([player, dummy])
	var state = controller.turn_manager.state
	assert_equal(int(state.active_index), 0, "player starts")
	controller.turn_manager.end_turn(0)
	assert_equal(int(state.active_index), 1, "dummy's turn begins")
	assert_true(state.is_in_move_phase(), "the dummy could act — but won't")
	# The tutorial skips it with the same action a player uses.
	assert_true(controller.turn_manager.submit_action(
			load(END_TURN).new(), 1), "skip accepted")
	assert_equal(int(state.active_index), 0, "back to the player")
	assert_equal(int(state.turn_number), 3, "the turn still advanced")


func test_menu_has_tutorial_entry() -> void:
	var menu: Node = load(MAIN_MENU).instantiate()
	assert_true(menu.get_node_or_null("%TutorialButton") is Button,
			"menu has TUTORIAL")
	assert_true(menu.get_node_or_null("%FightButton") is Button,
			"menu still has FIGHT")
	menu.free()


func test_tutorial_scene_has_lesson_ui() -> void:
	var scene: Node = load(TUTORIAL_SCENE).instantiate()
	_add_cleanup(scene)
	assert_true(scene.get_node_or_null("%StepLabel") is Label, "step label")
	assert_true(scene.get_node_or_null("%PromptLabel") is Label, "prompt label")
	assert_true(scene.get_node_or_null("%MenuButton") is Button, "menu button")
	assert_true(scene.get_node_or_null("PlayerMech") != null, "student mech")
	assert_true(scene.get_node_or_null("DummyMech") != null, "dummy mech")
	assert_true(scene.get_node_or_null("MatchController") != null, "match layer")
	assert_true(scene.get_node_or_null("Battlefield/TerrainSystem") != null,
			"terrain system")
	# The zone marker builds detached-safe (no tree) and in-tree alike.
	scene._build_zone_marker()
	assert_true(scene.get_child(scene.get_child_count() - 1) is MeshInstance3D,
			"zone marker added")
