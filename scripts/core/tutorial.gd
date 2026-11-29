extends Node3D
## Tutorial scene (S46): the eight roadmap lessons run as a real one-sided
## match — the player drives a Vulcan, a zeroed dummy waits far right, and
## this layer skips the dummy's turns through the normal action system.
## Match pacing comes through the Balance injection point (60s turns, zero
## wind). Facts are sampled per frame; completion derives from the pure
## step machine (tutorial_script.gd), reading the match's own S37 replay
## log for shots, carves, and dashes — no new instrumentation.

const TutorialScript := preload("res://scripts/match/tutorial_script.gd")
const EndTurnAction := preload("res://scripts/match/action_end_turn.gd")
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"

## The positioning-zone marker (lesson 8), in world space on the ledge.
const POSITION_ZONE := Rect2(14, 1.5, 4, 3)

@export var map_definition: Resource = null

var _facts: Dictionary = {}
var _step := 0
var _finished := false

@onready var _camera: Camera3D = $Camera3D
@onready var _match: Node = $MatchController
@onready var _terrain: Node3D = $Battlefield/TerrainSystem
@onready var _player: Node = $PlayerMech
@onready var _dummy: Node = $DummyMech


func _ready() -> void:
	# Tutorial pacing (S46): long turns injected through the controller's
	# Balance test point; zero wind comes from the map's own wind rule (S21
	# map rules win over balance at setup).
	_match._balance_test_cfg = TutorialScript.tutorial_balance(Balance.config)
	_match.map_definition = map_definition
	_terrain.map_definition = map_definition
	_match.player_index = 0
	# Spawns come from the tutorial map.
	if map_definition != null and map_definition.spawn_points.size() >= 2:
		_player.position = map_definition.spawn_points[0]
		_player.respawn_point = map_definition.spawn_points[0]
		_dummy.position = map_definition.spawn_points[1]
		_dummy.respawn_point = map_definition.spawn_points[1]
	_match.setup([_player, _dummy])
	_match.terrain = _terrain
	_camera.focus_node = _player
	_build_zone_marker()
	%MenuButton.pressed.connect(_on_menu)
	_show_step(0)


func _physics_process(delta: float) -> void:
	if _match.turn_manager == null:
		return
	if _match.turn_manager.state.match_result != &"":
		# The dummy died anyway: the lessons end early, gracefully.
		_finish(true)
		return
	_skip_dummy_turn()
	_sample_facts()
	var next := TutorialScript.first_incomplete(_facts)
	if next != _step:
		if next >= TutorialScript.step_count():
			_finish(false)
			return
		Fx.play("click")
		_show_step(next)


## The dummy has no driver: its turn is skipped instantly through the same
## action system a player uses (no cheating — the turn manager validates it).
func _skip_dummy_turn() -> void:
	var state = _match.turn_manager.state
	if state.active_index == 1 and state.is_in_move_phase():
		_match.turn_manager.submit_action(EndTurnAction.new(), 1)


## Accumulates the observed facts the step machine evaluates.
func _sample_facts() -> void:
	var state = _match.turn_manager.state
	var player_name := String(_player.display_name())
	var dummy_name := String(_dummy.display_name())
	# Movement: furthest horizontal distance from the spawn.
	var spawn_x: float = map_definition.spawn_points[0].x if map_definition != null \
			else _player.position.x
	_facts["move_delta_m"] = maxf(float(_facts.get("move_delta_m", 0.0)),
			absf(_player.position.x - spawn_x))
	# Aim: largest change from the resting 45°.
	_facts["aim_delta_deg"] = maxf(float(_facts.get("aim_delta_deg", 0.0)),
			absf(_player.aim_angle - 45.0))
	# Shots, carves and dashes come straight from the replay log (S37).
	var replay = _match.replay
	if replay != null:
		_facts["shot_fired"] = replay.events_of_type("shot").size() > 0
		_facts["carved_events"] = replay.events_of_type("terrain").size()
		for event in replay.events_of_type("ability"):
			var ability := String(event["data"]["ability"])
			if ability == "dash" or ability == "air_dash":
				_facts["dash_used"] = true
	# Jetpack: fuel spent from the tank.
	_facts["fuel_spent"] = maxf(float(_facts.get("fuel_spent", 0.0)),
			float(state.fuel_max.get(player_name, 0.0))
					- float(state.entity_fuel(player_name)))
	# Knockback: how far the blast shoved the dummy from its spawn.
	var dummy_spawn_x: float = map_definition.spawn_points[1].x if map_definition != null \
			else _dummy.position.x
	_facts["dummy_displacement_m"] = maxf(float(_facts.get("dummy_displacement_m", 0.0)),
			absf(_dummy.position.x - dummy_spawn_x))
	# Positioning: the player stands in the marked zone.
	var pos := Vector2(_player.position.x, _player.position.y)
	_facts["in_position_zone"] = pos.x >= POSITION_ZONE.position.x \
			and pos.x <= POSITION_ZONE.end.x \
			and pos.y >= POSITION_ZONE.position.y \
			and pos.y <= POSITION_ZONE.end.y


func _show_step(index: int) -> void:
	_step = index
	%StepLabel.text = "LESSON %d/%d — %s" % [index + 1,
			TutorialScript.step_count(), TutorialScript.step_title(index)]
	%PromptLabel.text = TutorialScript.step_prompt(index)


## All lessons done (or the match ended early): the roadmap's message goes
## up and the menu button takes focus.
func _finish(early: bool) -> void:
	if _finished:
		return
	_finished = true
	var line := TutorialScript.FINAL_LINE
	if early:
		line = "The dummy is down — lesson over. " + TutorialScript.FINAL_LINE
	%StepLabel.text = "LESSON %d/%d — DONE" % [TutorialScript.step_count(),
			TutorialScript.step_count()]
	%PromptLabel.text = line
	Fx.play("win")
	%MenuButton.visible = true
	%MenuButton.grab_focus()


func _on_menu() -> void:
	Fx.play("click")
	get_tree().change_scene_to_file(MAIN_MENU)


## The lesson-8 zone marker: the same translucent slab style the hazard
## zones use (readable side-on).
func _build_zone_marker() -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(POSITION_ZONE.size.x, POSITION_ZONE.size.y, 4.0)
	mesh_instance.mesh = box
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.3, 0.7, 0.4, 0.35)
	mesh_instance.material_override = mat
	mesh_instance.position = Vector3(POSITION_ZONE.get_center().x,
			POSITION_ZONE.get_center().y, 0.0)
	add_child(mesh_instance)
