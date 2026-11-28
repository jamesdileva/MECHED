extends Node3D
## Replay viewer (S38): scrubs a recorded match from user://replays/ — the
## presentation half of the S37 event log. The view is a RECONSTRUCTION,
## never a simulation: terrain is synced by restore + replaying the recorded
## carves, entities are non-physics displays placed at the log's sampled
## positions, and health/winner come from replay_player rebuilds. Pure logic
## (formatters, file listing, scrub state) is headless-testable; the scene
## only glues it to nodes.

const MatchReplayScript := preload("res://scripts/match/match_replay.gd")
const ReplayPlayerScript := preload("res://scripts/match/replay_player.gd")
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"

## Display colors for the entities (distinct from terrain's greens/browns).
const ENTITY_COLORS: Array = [Color(0.35, 0.6, 0.95), Color(0.95, 0.55, 0.25)]
## Event lines kept visible in the log panel.
const LOG_LINES := 12

var replay = null
var replay_player = null
## The scrubbed event index; -1 = before the first event (match-start state).
var index := -1
var _files: PackedStringArray = []
var _file_slot := 0
var _displays: Array = []


func _ready() -> void:
	%StartButton.pressed.connect(jump_start)
	%PrevButton.pressed.connect(step_back)
	%NextButton.pressed.connect(step_forward)
	%EndButton.pressed.connect(jump_end)
	%FileButton.pressed.connect(cycle_file)
	%BackButton.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU))
	%StartButton.grab_focus()
	_files = list_replays()
	if _files.is_empty():
		%TitleLabel.text = "NO REPLAYS YET — FINISH A MATCH FIRST"
		_refresh()
		return
	_file_slot = _files.size() - 1  # newest last in the sorted listing
	open_replay(_files[_file_slot])


## Loads a replay file and rebuilds the initial view. Returns false when the
## file is missing or unparseable.
func open_replay(path: String) -> bool:
	var loaded = MatchReplayScript.load_replay(path)
	if loaded == null:
		return false
	replay = loaded
	replay_player = ReplayPlayerScript.new()
	replay_player.load_replay(replay)
	index = -1
	_build_displays()
	var map_path := String(replay.meta.get("map_path", ""))
	%TitleLabel.text = "REPLAY · %s · %s · seed %s" % [map_path.get_file(),
			String(replay.meta.get("mode_path", "")).get_file(),
			String(replay.meta.get("seed", "?"))]
	if map_path != "" and ResourceLoader.exists(map_path):
		$TerrainSystem.map_definition = load(map_path)
		# In a live viewer _ready has run and the grid exists; detached
		# headless checks have no grid and verify the state logic only.
		if $TerrainSystem.grid != null:
			$TerrainSystem.restore()
	_sync_terrain()
	_refresh()
	return true


## Builds one non-physics display per recorded entity (box + name tag) —
## scrubbing moves these directly; nothing here may fight gravity.
func _build_displays() -> void:
	for display in _displays:
		if is_instance_valid(display):
			display.free()
	_displays.clear()
	var names: Array = replay.meta.get("entities", [])
	for i in names.size():
		var display := Node3D.new()
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 1.5, 1.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ENTITY_COLORS[i % ENTITY_COLORS.size()]
		box.material = mat
		mesh.mesh = box
		mesh.position.y = 0.75
		display.add_child(mesh)
		var tag := Label3D.new()
		tag.text = String(names[i])
		tag.font_size = 48
		tag.pixel_size = 0.01
		tag.position.y = 2.2
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		display.add_child(tag)
		$EntityDisplays.add_child(display)
		_displays.append(display)


func step_forward() -> void:
	if replay == null:
		return
	_apply_to(index + 1)


func step_back() -> void:
	if replay == null:
		return
	_apply_to(index - 1)


func jump_start() -> void:
	if replay == null:
		return
	_apply_to(-1)


func jump_end() -> void:
	if replay == null:
		return
	_apply_to(replay.events.size() - 1)


func cycle_file() -> void:
	_files = list_replays()
	if _files.is_empty():
		return
	_file_slot = (_file_slot + 1) % _files.size()
	open_replay(_files[_file_slot])


func _apply_to(new_index: int) -> void:
	index = clampi(new_index, -1, replay.events.size() - 1)
	_sync_terrain()
	_refresh()


## Terrain at the scrubbed index: restore from the map, then replay every
## recorded carve ≤ index in order (collapse checks fire exactly as they
## did). Detached headless checks have no grid yet and skip the visuals.
func _sync_terrain() -> void:
	var terrain: Node3D = $TerrainSystem
	if replay == null or terrain.grid == null:
		return
	terrain.restore()
	for event in replay.events:
		if int(event["i"]) > index:
			break
		if event["type"] == MatchReplayScript.TYPE_TERRAIN:
			var pos: Vector3 = event["data"]["position"]
			terrain.apply_explosion(pos, float(event["data"]["radius"]))


## Rebuilds every display surface from the scrubbed index.
func _refresh() -> void:
	%EventLabel.text = _log_text()
	%TurnLabel.text = _turn_text()
	%WinnerLabel.text = _winner_text()
	%HealthLabel.text = _health_text()
	if replay == null or replay_player == null:
		return
	var positions: Dictionary = replay_player.positions_at(index)
	for i in _displays.size():
		var entity_name: String = String(replay.meta["entities"][i])
		if positions.has(entity_name):
			_displays[i].position = positions[entity_name]


func _turn_text() -> String:
	if replay == null:
		return ""
	return "event %d/%d" % [index + 1, replay.events.size()]


func _winner_text() -> String:
	if replay_player == null:
		return ""
	var winner: String = replay_player.winner_at(index)
	return "%s wins the match" % winner if winner != "" else ""


func _health_text() -> String:
	if replay == null or replay_player == null:
		return ""
	var health: Dictionary = replay_player.rebuild_health_at(index)
	var starting: Dictionary = replay.meta.get("starting_health", {})
	var lines: Array = []
	for entity_name in replay.meta.get("entities", []):
		lines.append("%s  %.0f/%.0f" % [String(entity_name),
				float(health.get(entity_name, 0.0)),
				float(starting.get(entity_name, 100.0))])
	return "\n".join(lines)


func _log_text() -> String:
	if replay == null:
		return ""
	var lines: Array = []
	for event in replay.events:
		if int(event["i"]) > index:
			break
		var line := _event_line(event)
		if line != "":
			lines.append(line)
	if lines.is_empty():
		return "— start of match —"
	return "\n".join(lines.slice(maxi(0, lines.size() - LOG_LINES)))


## One human-readable line per event; positions samples ride with the turn
## line, so they render empty and are filtered out. Pure — headless-testable.
static func _event_line(event: Dictionary) -> String:
	var data: Dictionary = event["data"]
	var t := int(event["turn"])
	match String(event["type"]):
		MatchReplayScript.TYPE_TURN:
			return "T%d %s's turn" % [t, data["active"]]
		MatchReplayScript.TYPE_SHOT:
			return "T%d %s fires %s (power %.2f)" % [t, data["entity"],
					data["weapon"], data["power"]]
		MatchReplayScript.TYPE_IMPACT:
			return "T%d impact r%.1f at (%.1f, %.1f)" % [t, data["radius"],
					data["position"].x, data["position"].y]
		MatchReplayScript.TYPE_TERRAIN:
			return "T%d carve r%.1f at (%.1f, %.1f)" % [t, data["radius"],
					data["position"].x, data["position"].y]
		MatchReplayScript.TYPE_DAMAGE:
			return "T%d %s takes %.1f (%s)" % [t, data["entity"],
					data["amount"], data["source"]]
		MatchReplayScript.TYPE_ABILITY:
			return "T%d %s: %s" % [t, data["entity"], data["ability"]]
		MatchReplayScript.TYPE_WINNER:
			return "T%d WINNER: %s" % [t, data["winner"]]
	return ""


## Every saved replay under user://replays/, sorted ascending — the newest
## (unix-time names) sorts last. Pure over DirAccess — headless-testable.
static func list_replays() -> PackedStringArray:
	var files: PackedStringArray = []
	var dir := DirAccess.open(MatchReplayScript.REPLAY_DIR)
	if dir == null:
		return files
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if not dir.current_is_dir() and file.ends_with(".json"):
			files.append("%s/%s" % [MatchReplayScript.REPLAY_DIR, file])
		file = dir.get_next()
	dir.list_dir_end()
	files.sort()
	return files
