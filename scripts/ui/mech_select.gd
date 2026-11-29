extends Control
## Mech select (S20/S43): the chassis buttons are data-driven from the data
## folder itself — any MechDefinition dropped into res://data/mechs/ joins
## the roster (modifiers filtered out — they carry no max_health). Detail
## panel + AI difficulty cycle; controller-navigable.

const MECH_DIR := "res://data/mechs"
const DIFFICULTIES: Array = ["Easy", "Normal", "Hard", "Expert"]
const AITrainingScript := preload("res://scripts/ai/ai_training.gd")
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"
const MAP_SELECT := "res://scenes/menus/map_select.tscn"

var _difficulty_slot := 1  # Normal


## The roster is the data folder: every .tres with a max_health is a chassis.
static func chassis_paths() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(MECH_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if not dir.current_is_dir() and file.ends_with(".tres"):
			var res: Resource = load(MECH_DIR + "/" + file)
			if res != null and "max_health" in res:
				out.append(MECH_DIR + "/" + file)
		file = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _ready() -> void:
	var entries := chassis_paths()
	for path in entries:
		var def: Resource = load(path)
		var button := Button.new()
		button.text = String(def.display_name).to_upper()
		button.custom_minimum_size = Vector2(0, 40)
		button.focus_entered.connect(_show_detail.bind(def))
		button.pressed.connect(_on_chosen.bind(path))
		%ChassisButtons.add_child(button)
	_difficulty_slot = DIFFICULTIES.find(MatchSession.ai_difficulty)
	if _difficulty_slot < 0:
		_difficulty_slot = 1
	%DifficultyButton.text = "AI DIFFICULTY: %s" % DIFFICULTIES[_difficulty_slot].to_upper()
	%DifficultyButton.pressed.connect(_on_difficulty)
	%TrainingButton.text = "AI TRAINING: %s" % _training_label(
			String(MatchSession.ai_mode)).to_upper()
	%TrainingButton.pressed.connect(_on_training)
	%BackButton.pressed.connect(_on_back)
	var first: Button = %ChassisButtons.get_child(0)
	_show_detail(load(entries[0]))
	first.grab_focus()


func _show_detail(def: Resource) -> void:
	var lines: Array = [
		"HP %d    MASS %.1f    SPEED %.0f m/s" % [def.max_health, def.mass, def.max_speed],
	]
	var gadgets: Array = []
	if def.dash_speed > 0.0:
		gadgets.append("DASH")
	if def.jetpack_fuel > 0.0:
		gadgets.append("JETPACK")
	if def.weapon_modifier != null:
		for transformation in def.weapon_modifier.transformations:
			gadgets.append("%s -> %s" % [transformation.base_weapon, transformation.display_name])
	if gadgets.is_empty():
		lines.append("No special equipment")
	else:
		lines.append(" · ".join(gadgets))
	%DetailLabel.text = "\n".join(lines)


func _on_chosen(path: String) -> void:
	MatchSession.player_chassis = path
	get_tree().change_scene_to_file(MAP_SELECT)


func _on_difficulty() -> void:
	_difficulty_slot = (_difficulty_slot + 1) % DIFFICULTIES.size()
	MatchSession.ai_difficulty = DIFFICULTIES[_difficulty_slot]
	%DifficultyButton.text = "AI DIFFICULTY: %s" % DIFFICULTIES[_difficulty_slot].to_upper()


## The training cycle (S47): OFF → Movement → Terrain → Jetpack → OFF.
## A demo mode replaces difficulty/personality with the teaching profile and
## the opponent flies its showcase chassis.
func _on_training() -> void:
	MatchSession.ai_mode = AITrainingScript.next_mode(String(MatchSession.ai_mode))
	%TrainingButton.text = "AI TRAINING: %s" % _training_label(
			String(MatchSession.ai_mode)).to_upper()


func _training_label(mode: String) -> String:
	return mode if mode != "" else "OFF"


func _on_back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
