extends Node3D
## Battle scene (S01–S21).
##
## Assembles battlefield, mechs, the match layer, side-on camera, and HUDs.
## The flow (S20/S21) parameterizes it through MatchSession: the player's
## chassis, AI difficulty, and map are chosen in the menus and applied at
## setup. Gameplay systems attach under Main as sprints add them; this node
## never implements game rules itself.

const AITrainingScript := preload("res://scripts/ai/ai_training.gd")

@onready var _camera: Camera3D = $Camera3D
@onready var _match: Node = $MatchController
@onready var _victory: Control = %VictoryOverlay
@onready var _result_label: Label = %ResultLabel
@onready var _rematch_button: Button = %RematchButton

## The timestamp of the last blast the camera shook for (S45: shake fires
## once per impact, not every frame the impact hold stays fresh).
var _last_shaken_impact := 0


func _ready() -> void:
	# Match flow (S20/S21): the menus chose the player's chassis, difficulty,
	# and battlefield. Spectator (S38): no player side — both entities are
	# AI-driven; the chassis pick names AI 1, the scene's second mech is AI 2.
	if MatchSession.spectator:
		_match.player_index = -1
	$Mech.definition = load(MatchSession.player_chassis)
	_match.ai_difficulty = MatchSession.ai_difficulty
	# Training demo (S47): the opponent flies the chassis that best shows
	# the mechanic being taught (Strider/Bastion/Wraith).
	var training: Dictionary = AITrainingScript.profile_for(
			String(MatchSession.ai_mode))
	if not training.is_empty():
		$DummyMech.definition = load(training["chassis"])
	var map_definition: Resource = load(MatchSession.map_path)
	_match.map_definition = map_definition
	$Battlefield/TerrainSystem.map_definition = map_definition
	_apply_map_spawns(map_definition)
	_match.setup([$Mech, $DummyMech])
	_match.terrain = $Battlefield/TerrainSystem
	_rematch_button.pressed.connect(_on_rematch)
	%MenuButton.pressed.connect(_on_menu)


## Spawns come from the map (S21): positions and respawn points for both
## mechs, plus map-driven movement bounds.
func _apply_map_spawns(map_definition: Resource) -> void:
	if map_definition.spawn_points.size() >= 2:
		$Mech.position = map_definition.spawn_points[0]
		$Mech.respawn_point = map_definition.spawn_points[0]
		$DummyMech.position = map_definition.spawn_points[1]
		$DummyMech.respawn_point = map_definition.spawn_points[1]
	for mech in [$Mech, $DummyMech]:
		mech.apply_map_bounds(map_definition)


func _process(_delta: float) -> void:
	if _match == null or _match.turn_manager == null:
		return
	# S27 camera: the match layer chooses the focus (live shell first, else
	# the active mech); the camera handles framing, holds, and overview.
	_camera.focus_node = _match.camera_focus_node()
	_camera.impact = _match.last_impact
	# S45 trauma shake: a NEW blast (fresh timestamp) kicks the camera,
	# scaled by the blast radius through FxConfig.
	if _match.last_impact.get("at", 0) != _last_shaken_impact:
		_last_shaken_impact = int(_match.last_impact.get("at", 0))
		_camera.add_trauma(float(_match.last_impact.get("radius", 0.0))
				* float(Fx.config.shake_per_radius))
	# Victory/defeat overlay (S20): shows once when the match ends, then
	# grabs focus so REMATCH / MAIN MENU are controller-navigable.
	if _match.turn_manager.state.match_result != &"" and not _victory.visible:
		var winner: String = _match.turn_manager.state.winner
		_result_label.text = result_text(_match.player_index < 0, winner,
				String($Mech.display_name()),
				String(_match.turn_manager.state.match_result))
		_victory.visible = true
		_rematch_button.grab_focus()
		Fx.play("win")


## The overlay line (S38): a spectator has no side to cheer for — the result
## names the winner. Pure so the flow is headless-testable.
static func result_text(spectator: bool, winner: String, player_name: String,
		match_result: String) -> String:
	if spectator:
		return match_result
	return "VICTORY" if winner == player_name else "DEFEAT"


func _unhandled_input(event: InputEvent) -> void:
	# Debug tooling (implementation-guide §17) uses raw keys on purpose —
	# it is developer-only and outside the device-agnostic action contract.
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1:
			for mech in get_tree().get_nodes_in_group("mech"):
				mech.respawn()
		elif event.physical_keycode == KEY_F2:
			# Feel-evaluation tool (S25): cycle time scale for slow-motion
			# inspection of explosions, dashes, and knockback arcs.
			var next_scale: float = 0.5 if Engine.time_scale == 1.0 \
					else (0.25 if Engine.time_scale == 0.5 else 1.0)
			Engine.time_scale = next_scale
			print("time_scale -> %.2f" % next_scale)
		elif event.physical_keycode == KEY_F3:
			# Hide the debug HUD to read the fight from the combat UI alone.
			$DebugHUD.visible = not $DebugHUD.visible
		elif event.physical_keycode == KEY_F4:
			# Regenerate the battlefield from the map (S26 destruction
			# quality): craters and collapsed structures fully restored.
			$Battlefield/TerrainSystem.restore()
		elif event.is_action_pressed("camera_overview"):
			# S27 map overview toggle — C / R3 stick click.
			$Camera3D.toggle_overview()


func _on_rematch() -> void:
	# MatchSession persists: the reload keeps the chosen chassis/difficulty/map.
	get_tree().reload_current_scene()


func _on_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")
