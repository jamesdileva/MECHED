extends "res://tests/test_base.gd"
## S38 replay viewer: the presentation half of the S37 log. The scrub state
## (open → step → jump) reconstructs positions, health, and winner from the
## events; pure helpers (event lines, file listing) are tested directly and
## the scene glues them to nodes (verified by structure checks + smoke runs).

const MATCH_REPLAY := "res://scripts/match/match_replay.gd"
const VIEWER := "res://scripts/ui/replay_viewer.gd"
const VIEWER_SCENE := "res://scenes/menus/replay_viewer.tscn"
const SCRUB_FILE := "user://replays/test_s38_scrub.json"
const EPS := 0.0001


func _scrub_replay() -> void:
	# A tiny deterministic log: turn → positions → shot → damage → turn →
	# positions → winner (7 events, indices 0..6).
	var replay: RefCounted = load(MATCH_REPLAY).new()
	replay.begin({"entities": ["A", "B"], "seed": "42",
			"map_path": "",
			"starting_health": {"A": 100.0, "B": 100.0}})
	replay.record("turn", {"active": "A", "wind": Vector2.ZERO}, 1)
	replay.record("positions", {"A": Vector3(0, 1, 0), "B": Vector3(10, 1, 0)}, 1)
	replay.record("shot", {"entity": "A", "weapon": "Rocket", "power": 0.8,
			"angle": 45.0, "origin": Vector3(0, 2, 0)}, 1)
	replay.record("damage", {"entity": "B", "amount": 18.0, "source": "shot",
			"health_after": 82.0}, 1)
	replay.record("turn", {"active": "B", "wind": Vector2.ZERO}, 2)
	replay.record("positions", {"A": Vector3(2, 1, 0), "B": Vector3(10, 1, 0)}, 2)
	replay.record("winner", {"winner": "B"}, 3)
	assert_true(replay.save_replay(SCRUB_FILE), "scrub replay saved")


func _viewer() -> Node:
	var viewer: Node = load(VIEWER_SCENE).instantiate()
	_add_cleanup(viewer)
	return viewer


func test_viewer_scene_has_controls() -> void:
	var viewer: Node = _viewer()
	for button_name in ["StartButton", "PrevButton", "NextButton", "EndButton",
			"FileButton", "BackButton"]:
		assert_true(viewer.get_node_or_null("%" + button_name) is Button,
				"viewer has %s" % button_name)
	for label_name in ["TitleLabel", "HealthLabel", "EventLabel", "TurnLabel",
			"WinnerLabel"]:
		assert_true(viewer.get_node_or_null("%" + label_name) is Label,
				"viewer has %s" % label_name)
	assert_true(viewer.get_node_or_null("TerrainSystem") != null,
			"viewer has terrain")
	assert_true(viewer.get_node_or_null("EntityDisplays") != null,
			"viewer has entity displays")
	assert_true(viewer.get_node_or_null("Camera3D") != null,
			"viewer has a camera")


func test_event_lines_cover_every_type() -> void:
	var line: Dictionary = {"i": 0, "turn": 1, "data": {}}
	line["type"] = "turn"
	line["data"] = {"active": "A"}
	assert_equal(load(VIEWER)._event_line(line), "T1 A's turn", "turn line")
	line["type"] = "shot"
	line["data"] = {"entity": "A", "weapon": "Rocket", "power": 0.8,
			"angle": 45.0, "origin": Vector3.ZERO}
	assert_equal(load(VIEWER)._event_line(line), "T1 A fires Rocket (power 0.80)",
			"shot line")
	line["type"] = "impact"
	line["data"] = {"position": Vector3(12.5, 3.0, 0.0), "radius": 2.5}
	assert_true(load(VIEWER)._event_line(line) == "T1 impact r2.5 at (12.5, 3.0)",
			"impact line")
	line["type"] = "terrain"
	line["data"] = {"position": Vector3(4.0, -1.0, 0.0), "radius": 2.0}
	assert_true(load(VIEWER)._event_line(line) == "T1 carve r2.0 at (4.0, -1.0)",
			"terrain line")
	line["type"] = "damage"
	line["data"] = {"entity": "B", "amount": 18.0, "source": "shot",
			"health_after": 82.0}
	assert_equal(load(VIEWER)._event_line(line), "T1 B takes 18.0 (shot)",
			"damage line")
	line["type"] = "ability"
	line["data"] = {"entity": "B", "ability": "anchor"}
	assert_equal(load(VIEWER)._event_line(line), "T1 B: anchor", "ability line")
	line["type"] = "winner"
	line["data"] = {"winner": "B"}
	assert_equal(load(VIEWER)._event_line(line), "T1 WINNER: B", "winner line")
	line["type"] = "positions"
	line["data"] = {"A": Vector3.ZERO}
	assert_equal(load(VIEWER)._event_line(line), "",
			"position samples ride with the turn line")


func test_list_replays_finds_saved_files_sorted() -> void:
	# Two files with distinct names: the ascending sort puts the
	# "newer" (later-named) file last, which is how the viewer starts.
	var a: RefCounted = load(MATCH_REPLAY).new()
	a.begin({"entities": ["A"]})
	assert_true(a.save_replay("user://replays/test_s38_a.json"), "a saved")
	var b: RefCounted = load(MATCH_REPLAY).new()
	b.begin({"entities": ["B"]})
	assert_true(b.save_replay("user://replays/test_s38_b.json"), "b saved")
	var files: PackedStringArray = load(VIEWER).list_replays()
	var slot_a := files.find("user://replays/test_s38_a.json")
	var slot_b := files.find("user://replays/test_s38_b.json")
	assert_true(slot_a >= 0 and slot_b >= 0, "both files listed")
	assert_true(slot_b > slot_a, "newer file sorts last (viewer starts there)")
	DirAccess.remove_absolute("user://replays/test_s38_a.json")
	DirAccess.remove_absolute("user://replays/test_s38_b.json")


func test_open_replay_builds_state_and_displays() -> void:
	_scrub_replay()
	var viewer: Node = _viewer()
	assert_true(viewer.open_replay(SCRUB_FILE), "replay opens")
	assert_equal(viewer.index, -1, "scrub starts before the first event")
	assert_equal(viewer.replay.events.size(), 7, "all events loaded")
	assert_equal(viewer._displays.size(), 2, "one display per recorded entity")
	assert_true(viewer.get_node("%TitleLabel").text.contains("seed 42"),
			"title names the seed")
	assert_true(viewer.get_node("%HealthLabel").text.contains("A  100/100"),
			"health shows the starting value")
	assert_true(viewer.get_node("%HealthLabel").text.contains("B  100/100"),
			"health shows the starting value")
	assert_equal(viewer.get_node("%TurnLabel").text, "event 0/7",
			"turn line counts events")
	assert_true(viewer.get_node("%EventLabel").text.contains("start of match"),
			"empty scrub shows the start line")
	DirAccess.remove_absolute(SCRUB_FILE)


func test_scrub_steps_through_events() -> void:
	_scrub_replay()
	var viewer: Node = _viewer()
	assert_true(viewer.open_replay(SCRUB_FILE), "replay opens")
	# Two steps land on the positions event: entities placed, shot not yet.
	viewer.step_forward()
	viewer.step_forward()
	assert_equal(viewer.index, 1, "two steps → index 1")
	assert_true(viewer.get_node("%EventLabel").text.contains("A's turn"),
			"log shows the turn line")
	assert_true(viewer.get_node("%EventLabel").text.contains("position 1")
			== false, "position samples render no line")
	var pos_a: Vector3 = viewer._displays[0].position
	assert_true(pos_a == Vector3(0, 1, 0), "display A at the sampled position")
	var pos_b: Vector3 = viewer._displays[1].position
	assert_true(pos_b == Vector3(10, 1, 0), "display B at the sampled position")
	# The winner event is the last one: jumping to the end shows it.
	viewer.jump_end()
	assert_equal(viewer.index, 6, "end jump lands on the last event")
	assert_true(viewer.get_node("%WinnerLabel").text.contains("B wins"),
			"winner shown once declared")
	# One step back un-declares it: the winner line disappears.
	viewer.step_back()
	assert_equal(viewer.get_node("%WinnerLabel").text, "", "no winner before")
	assert_true(viewer.get_node("%HealthLabel").text.contains("B  82/100"),
			"health timeline rebuilt at the scrubbed index")
	DirAccess.remove_absolute(SCRUB_FILE)


func test_open_replay_missing_file_fails_clean() -> void:
	var viewer: Node = _viewer()
	assert_true(viewer.open_replay("user://replays/does_not_exist_s38.json")
			== false, "missing file fails cleanly")
	assert_equal(viewer.get_node("%TurnLabel").text, "", "no state to show")
	# Cycling with leftover replays from earlier runs may load one — the
	# contract here is only that the empty/missing case never crashes.
	viewer.cycle_file()
