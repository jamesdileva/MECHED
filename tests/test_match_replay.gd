extends "res://tests/test_base.gd"
## S37 match replay: the event log records actions, positions, shots,
## terrain changes, damage, and abilities; playback reconstructs state by
## replaying events (health timeline, terrain carves, positions) at any
## point in the match. Recording is passive — no behavior change.

const MATCH_REPLAY := "res://scripts/match/match_replay.gd"
const REPLAY_PLAYER := "res://scripts/match/replay_player.gd"
const MATCH_CONTROLLER := "res://scripts/match/match_controller.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const STANDARD := "res://data/mechs/standard_mech.tres"
const BASTION := "res://data/mechs/bastion.tres"
const GRID := "res://scripts/terrain/terrain_grid.gd"
const EPS := 0.0001


func _mech(def_path: String) -> Node:
	var mech: Node = load(MECH).instantiate()
	_add_cleanup(mech)
	mech.definition = load(def_path)
	return mech


func _controller(def_a: String, def_b: String) -> Node:
	var mech1: Node = _mech(def_a)
	var mech2: Node = _mech(def_b)
	var controller: Node = load(MATCH_CONTROLLER).new()
	_add_cleanup(controller)
	controller.setup([mech1, mech2])
	return controller


func _events_of(controller: Node, type: String) -> Array:
	return controller.replay.events_of_type(type)


func test_recorder_stamps_events_with_turn_and_index() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"]})
	assert_true(replay.events.is_empty(), "begin opens an empty log")
	assert_equal(replay.meta["entities"], ["A", "B"], "meta snapshot stored")
	var first: Dictionary = replay.record("turn", {"active": "A"}, 1)
	assert_equal(first["i"], 0, "first event gets index 0")
	var second: Dictionary = replay.record("damage", {"entity": "A"}, 1)
	assert_equal(second["i"], 1, "indexes are sequential")
	assert_equal(first["turn"], 1, "turn stamped")
	replay.begin({})
	assert_true(replay.events.is_empty(), "begin clears previous events")


func test_setup_records_meta_and_first_turn() -> void:
	var controller: Node = _controller(STANDARD, BASTION)
	var replay: RefCounted = controller.replay
	assert_true(replay != null, "controller opens a replay log at setup")
	var names: Array = replay.meta["entities"]
	assert_equal(names.size(), 2, "two entities in the snapshot")
	assert_true(String(names[0]) != String(names[1]), "names uniqued")
	# The seed is a numeric string: JSON doubles would round a uint64 seed.
	assert_true(replay.meta["seed"] is String and replay.meta["seed"] != "",
			"seed stored as a string")
	assert_true(replay.meta["map_path"] != "" and replay.meta["mode_path"] != "",
			"map and mode paths snapshotted")
	assert_true(replay.meta.has("difficulty") and replay.meta.has("personality"),
			"AI settings snapshotted")
	var bastion_name := String(names[1])
	assert_true(replay.meta["loadouts"][bastion_name].size() >= 1,
			"loadouts snapshotted per entity")
	assert_true(replay.meta["starting_health"][bastion_name] > 0.0,
			"starting health snapshotted")
	var turns: Array = _events_of(controller, "turn")
	assert_equal(turns.size(), 1, "turn 1 recorded at setup")
	assert_equal(turns[0]["data"]["active"], String(names[0]),
			"entity 0 starts active")
	assert_true(turns[0]["data"]["wind"] is Vector2, "wind snapshotted")
	var positions: Array = _events_of(controller, "positions")
	assert_equal(positions.size(), 1, "positions sampled at turn 1")
	assert_true(positions[0]["data"][String(names[0])] is Vector3,
			"positions are Vector3 per entity")


func test_turn_transition_records_new_turn_and_positions() -> void:
	var controller: Node = _controller(STANDARD, STANDARD)
	var names: Array = controller.replay.meta["entities"]
	var mech1: Node = controller.entities[0]
	mech1.position = Vector3(5.0, 2.0, 0.0)
	controller.turn_manager.end_turn(0)
	controller._record_replay_turn()
	var turns: Array = _events_of(controller, "turn")
	assert_equal(turns.size(), 2, "new turn recorded")
	assert_equal(turns[1]["data"]["active"], String(names[1]),
			"entity 1 takes over")
	assert_equal(turns[1]["turn"], 2, "turn number stamped")
	var positions: Array = _events_of(controller, "positions")
	assert_equal(positions.size(), 2, "positions sampled again")
	assert_almost_equal(float(positions[1]["data"][String(names[0])].x), 5.0, EPS,
			"second sample reflects the mech's moved position")


func test_damage_events_carry_amount_source_and_health() -> void:
	var controller: Node = _controller(STANDARD, STANDARD)
	var name1 := String(controller.entities[0].display_name())
	var max_health: float = controller.turn_manager.state.entity_max_health(name1)
	controller._apply_damage(controller.entities[0], 25.0)
	var damages: Array = _events_of(controller, "damage")
	assert_equal(damages.size(), 1, "damage recorded")
	assert_almost_equal(float(damages[0]["data"]["amount"]), 25.0, EPS,
			"applied amount recorded")
	assert_equal(damages[0]["data"]["source"], "shot", "default source is shot")
	assert_almost_equal(float(damages[0]["data"]["health_after"]),
			max_health - 25.0, EPS, "resulting health recorded")
	controller._apply_damage(controller.entities[0], 10.0, "zone")
	# events_of_type returns a fresh array — re-query for the second event.
	damages = _events_of(controller, "damage")
	assert_equal(damages[1]["data"]["source"], "zone", "zone source labeled")


func test_zone_tick_records_zone_sourced_damage() -> void:
	var controller: Node = _controller(STANDARD, STANDARD)
	var mech1: Node = controller.entities[0]
	mech1.position = Vector3(0.0, 1.0, 0.0)
	# The second mech stands clear of the zone (detached instances default to
	# the origin, which would otherwise sit inside the region too).
	controller.entities[1].position = Vector3(100.0, 100.0, 0.0)
	# A lava zone under the mech: the tick burns it exactly like a match would.
	controller._zones = [{"region": Rect2(-2, -2, 4, 4), "dps": 20.0}]
	controller._tick_zones(1.0)
	var damages: Array = _events_of(controller, "damage")
	assert_equal(damages.size(), 1, "zone damage recorded")
	assert_equal(damages[0]["data"]["source"], "zone", "tick routes source=zone")
	assert_almost_equal(float(damages[0]["data"]["amount"]), 20.0, EPS,
			"dps × delta applied")


func test_winner_recorded_once_with_totals() -> void:
	var controller: Node = _controller(STANDARD, STANDARD)
	var name1 := String(controller.entities[0].display_name())
	var name2 := String(controller.entities[1].display_name())
	controller._apply_damage(controller.entities[1], 10.0)
	controller._apply_damage(controller.entities[1], 99999.0)
	assert_equal(controller.replay.winner(), name1, "survivor wins")
	assert_equal(_events_of(controller, "winner").size(), 1, "winner recorded once")
	var totals: Dictionary = controller.replay.damage_totals()
	assert_almost_equal(float(totals[name2]), 100009.0, EPS,
			"both damage events totaled")


func test_shot_recorded_through_release_path() -> void:
	# The full release path spawns a projectile into the current scene, which
	# script mode cannot provide (nodes added during _initialize never enter
	# the tree). Drive the submission + recording halves directly — the spawn
	# half is covered by the scene smoke run.
	var controller: Node = _controller(STANDARD, STANDARD)
	var name1 := String(controller.entities[0].display_name())
	assert_equal(_events_of(controller, "shot").size(), 0,
			"no shot recorded before firing")
	var action = load("res://scripts/match/action_fire.gd").new()
	action.power = 1.0
	assert_true(controller.turn_manager.submit_action(action, 0),
			"fire action accepted for the active entity")
	assert_true(controller.turn_manager.state.is_resolving(),
			"submission moved the turn to RESOLVING")
	controller._record_shot(controller.entities[0], 1.0)
	var shot_events: Array = _events_of(controller, "shot")
	assert_equal(shot_events.size(), 1, "shot recorded")
	assert_equal(shot_events[0]["data"]["entity"], name1, "shooter recorded")
	assert_equal(shot_events[0]["data"]["weapon"], "Rocket",
			"armed weapon recorded")
	assert_almost_equal(float(shot_events[0]["data"]["power"]), 1.0, EPS,
			"charge power recorded")
	assert_true(shot_events[0]["data"]["origin"] is Vector3,
			"origin recorded as Vector3")
	assert_almost_equal(float(shot_events[0]["data"]["angle"]),
			float(controller.entities[0].aim_angle), EPS, "aim angle recorded")


func test_replay_player_rebuilds_health_timeline() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "starting_health": {"A": 100.0, "B": 100.0}})
	replay.record("turn", {"active": "A"}, 1)
	var d1: Dictionary = replay.record("damage",
			{"entity": "A", "amount": 30.0, "source": "shot", "health_after": 70.0}, 1)
	replay.record("damage",
			{"entity": "B", "amount": 10.0, "source": "zone", "health_after": 90.0}, 1)
	var d2: Dictionary = replay.record("damage",
			{"entity": "A", "amount": 40.0, "source": "shot", "health_after": 30.0}, 2)
	var player: RefCounted = load(REPLAY_PLAYER).new()
	player.load_replay(replay)
	var early: Dictionary = player.rebuild_health_at(int(d1["i"]))
	assert_almost_equal(float(early["A"]), 70.0, EPS, "first hit applied")
	assert_almost_equal(float(early["B"]), 100.0, EPS, "later hit not yet")
	var end: Dictionary = player.rebuild_health_at(player.event_count() - 1)
	assert_almost_equal(float(end["A"]), 30.0, EPS, "second hit applied")
	assert_almost_equal(float(end["B"]), 90.0, EPS, "zone hit applied")
	var start: Dictionary = player.rebuild_health_at(-1)
	assert_almost_equal(float(start["A"]), 100.0, EPS,
			"before any damage = meta starting health")


func test_replay_player_rebuilds_terrain_from_carves() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"]})
	replay.record("turn", {"active": "A"}, 1)
	var pre_carve: Dictionary = replay.record("positions", {}, 1)
	var carve: Dictionary = replay.record("terrain",
			{"position": Vector3(0.0, -1.0, 0.0), "radius": 2.0}, 1)
	var player: RefCounted = load(REPLAY_PLAYER).new()
	player.load_replay(replay)
	var before: RefCounted = load(GRID).new()
	before.create(240, 48, 0.25, -30.0, 8.0)
	before.fill_ground(0.0, -5.0)
	player.rebuild_terrain_at(int(pre_carve["i"]), before)
	assert_true(before.is_solid_world(Vector2(0.0, -1.0)),
			"before the carve the ground is intact")
	var after: RefCounted = load(GRID).new()
	after.create(240, 48, 0.25, -30.0, 8.0)
	after.fill_ground(0.0, -5.0)
	var returned = player.rebuild_terrain_at(int(carve["i"]), after)
	assert_true(returned == after, "the caller's grid is returned")
	assert_true(not after.is_solid_world(Vector2(0.0, -1.0)),
			"recorded carve reproduced")


func test_replay_player_position_shot_and_winner_queries() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "starting_health": {"A": 100.0, "B": 100.0}})
	replay.record("turn", {"active": "A"}, 1)
	var pos1: Dictionary = replay.record("positions",
			{"A": Vector3(0, 1, 0), "B": Vector3(10, 1, 0)}, 1)
	var shot: Dictionary = replay.record("shot",
			{"entity": "A", "weapon": "Rocket", "power": 0.8,
			 "angle": 45.0, "origin": Vector3(0, 2, 0)}, 1)
	var win: Dictionary = replay.record("winner", {"winner": "A"}, 3)
	var player: RefCounted = load(REPLAY_PLAYER).new()
	player.load_replay(replay)
	var positions: Dictionary = player.positions_at(int(pos1["i"]) + 5)
	assert_almost_equal(float(positions["A"].x), 0.0, EPS,
			"last sample wins past its index")
	assert_true(player.positions_at(int(pos1["i"]) - 1).is_empty(),
			"no positions before the first sample")
	var shots: Array = player.shots_through(int(shot["i"]))
	assert_equal(shots.size(), 1, "shot query finds the shot")
	assert_almost_equal(float(shots[0]["power"]), 0.8, EPS, "power queried")
	assert_equal(player.winner_at(int(win["i"]) - 1), "", "undecided before")
	assert_equal(player.winner_at(int(win["i"])), "A", "winner after")


func test_replay_player_damage_totals_seek() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "starting_health": {"A": 100.0, "B": 100.0}})
	var d1: Dictionary = replay.record("damage",
			{"entity": "A", "amount": 30.0, "source": "shot", "health_after": 70.0}, 1)
	var d2: Dictionary = replay.record("damage",
			{"entity": "A", "amount": 40.0, "source": "shot", "health_after": 30.0}, 2)
	var player: RefCounted = load(REPLAY_PLAYER).new()
	player.load_replay(replay)
	var mid: Dictionary = player.damage_totals_at(int(d1["i"]))
	assert_almost_equal(float(mid["A"]), 30.0, EPS, "seek stops between hits")
	var end: Dictionary = player.damage_totals_at(int(d2["i"]))
	assert_almost_equal(float(end["A"]), 70.0, EPS, "both hits totaled")


func test_serialization_round_trips_through_json() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "seed": "12345",
			"starting_health": {"A": 100.0, "B": 100.0}})
	replay.record("turn", {"active": "A", "wind": Vector2(1.5, -2.0)}, 1)
	replay.record("positions", {"A": Vector3(0.5, 1.25, 0.0)}, 1)
	replay.record("damage",
			{"entity": "A", "amount": 30.0, "source": "shot", "health_after": 70.0}, 1)
	# The JSON hop must be lossless for Godot-only payloads (Vectors).
	var restored: RefCounted = load(MATCH_REPLAY).new()
	restored.from_dict(JSON.parse_string(JSON.stringify(replay.to_dict())))
	assert_equal(String(restored.meta["seed"]), "12345", "seed survives exactly")
	assert_equal(restored.events.size(), 3, "all events survive")
	var turn: Dictionary = restored.events[0]
	assert_true(turn["data"]["wind"] is Vector2 and
			turn["data"]["wind"] == Vector2(1.5, -2.0), "wind round-trips exactly")
	var pos: Dictionary = restored.events[1]["data"]
	assert_true(pos["A"] == Vector3(0.5, 1.25, 0.0), "position round-trips exactly")
	var damage: Dictionary = restored.events[2]["data"]
	assert_equal(damage["source"], "shot", "data fields round-trip")
	# And the direct dict path (no JSON) matches the JSON path.
	var direct: RefCounted = load(MATCH_REPLAY).new()
	direct.from_dict(replay.to_dict())
	assert_true(var_to_str(direct.events) == var_to_str(restored.events),
			"dict and JSON paths agree")


func test_save_and_load_replay_file() -> void:
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "seed": "999",
			"starting_health": {"A": 100.0, "B": 100.0}})
	replay.record("turn", {"active": "A"}, 1)
	replay.record("winner", {"winner": "B"}, 5)
	var path := "user://replays/test_s37_replay.json"
	assert_true(replay.save_replay(path), "save succeeds")
	var loaded: RefCounted = load(MATCH_REPLAY).load_replay(path)
	assert_true(loaded != null, "load succeeds")
	assert_equal(String(loaded.meta["seed"]), "999", "meta restored")
	assert_equal(loaded.events.size(), 2, "events restored")
	assert_equal(loaded.winner(), "B", "winner restored")
	DirAccess.remove_absolute(path)
	assert_true(load(MATCH_REPLAY).load_replay(path) == null,
			"missing file loads as null")


func test_ability_events_recorded() -> void:
	var controller: Node = _controller(STANDARD, BASTION)
	var name2 := String(controller.entities[1].display_name())
	controller._record_ability(controller.entities[1], "anchor")
	var abilities: Array = _events_of(controller, "ability")
	assert_equal(abilities.size(), 1, "ability recorded")
	assert_equal(abilities[0]["data"]["entity"], name2, "entity recorded")
	assert_equal(abilities[0]["data"]["ability"], "anchor", "ability recorded")
	# Hold transitions key off the mechanic's state flag: a mech not yet
	# climbing/hovering records the hold start, an active hold does not.
	var mech1: Node = controller.entities[0]
	assert_true(not controller._hold_state_active(mech1, "wall_climb"),
			"hold starts inactive")
	mech1.climbing = true
	assert_true(controller._hold_state_active(mech1, "wall_climb"),
			"active hold detected")
	mech1.hovering = true
	assert_true(controller._hold_state_active(mech1, "hover"), "hover detected")
