extends "res://tests/test_base.gd"
## S38 spectator mode: every entity is AI-driven (player_index = -1), each
## entity owns an independent driver, and the fire hand-off routes through
## the ACTIVE entity's driver — the old shared-driver version would submit
## from the wrong side in AI vs AI. Plus the menu entries and the pure
## result-text rule.

const MATCH_CONTROLLER := "res://scripts/match/match_controller.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const STANDARD := "res://data/mechs/standard_mech.tres"
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"
const MAIN := "res://scripts/core/main.gd"
const SESSION := "res://scripts/core/match_session.gd"
const EPS := 0.0001


func _controller() -> Node:
	var mech1: Node = load(MECH).instantiate()
	_add_cleanup(mech1)
	var mech2: Node = load(MECH).instantiate()
	_add_cleanup(mech2)
	mech1.definition = load(STANDARD)
	mech2.definition = load(STANDARD)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller.setup([mech1, mech2])
	return controller


func test_session_spectator_defaults_off() -> void:
	var session = load(SESSION).new()
	_add_cleanup(session)
	assert_true(session.spectator == false, "spectator defaults off")


func test_per_entity_drivers_are_independent() -> void:
	var controller: Node = _controller()
	# Each AI mech gets its own driver state machine — a spectator match runs
	# two, and turn state (phase, plan, aim) must never leak across sides.
	controller._drive_ai(controller.entities[0], 0, 1.0 / 60.0)
	controller._drive_ai(controller.entities[1], 1, 1.0 / 60.0)
	assert_true(controller._ai_drivers[0] != null, "entity 0 has a driver")
	assert_true(controller._ai_drivers[1] != null, "entity 1 has a driver")
	assert_true(controller._ai_drivers[0] != controller._ai_drivers[1],
			"drivers are independent instances")
	assert_true(controller._ai_driver(-1) == null, "out-of-range index is null")
	assert_true(controller._ai_driver(99) == null, "out-of-range index is null")


func test_active_driver_follows_turn_and_skips_player() -> void:
	var controller: Node = _controller()
	assert_true(controller.player_index == 0, "default is the player at index 0")
	assert_true(controller._active_ai_driver() == null,
			"the player's own turn has no AI driver")
	controller.turn_manager.end_turn(0)
	var driver1 = controller._active_ai_driver()
	assert_true(driver1 != null, "entity 1's turn yields its driver")
	# Spectator: no player at all — entity 0's turn yields ITS driver.
	controller.player_index = -1
	controller.turn_manager.end_turn(1)
	var driver0 = controller._active_ai_driver()
	assert_true(driver0 != null, "spectator: entity 0's turn yields its driver")
	assert_true(driver0 != driver1, "the two sides never share a driver")


func test_menu_has_spectate_and_replays() -> void:
	var menu: Node = load(MAIN_MENU).instantiate()
	assert_true(menu.get_node_or_null("%SpectateButton") is Button,
			"menu has SPECTATE")
	assert_true(menu.get_node_or_null("%ReplaysButton") is Button,
			"menu has REPLAYS")
	assert_true(menu.get_node_or_null("%FightButton") is Button,
			"menu still has FIGHT")
	menu.free()


func test_result_text_rule_is_pure() -> void:
	var main = load(MAIN)
	assert_equal(main.result_text(true, "A", "B", "A wins the match"),
			"A wins the match", "spectator: the result names the winner")
	assert_equal(main.result_text(false, "B", "B", "B wins the match"),
			"VICTORY", "player side won")
	assert_equal(main.result_text(false, "A", "B", "A wins the match"),
			"DEFEAT", "player side lost")
