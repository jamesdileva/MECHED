extends Control
## Map select (S20/S21/S43): the buttons are data-driven from the data folder
## itself — any MapDefinition dropped into res://data/maps/ joins the list;
## the same match system loads any of them without code changes.

const BATTLE := "res://scenes/main/main.tscn"
const MECH_SELECT := "res://scenes/menus/mech_select.tscn"
const MAP_DIR := "res://data/maps"


## The battlefield list is the data folder: every non-hidden .tres is a
## MapDefinition (hidden maps like the tutorial load only via their scene).
static func map_paths() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(MAP_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if not dir.current_is_dir() and file.ends_with(".tres"):
			var map: Resource = load(MAP_DIR + "/" + file)
			if map != null and not map.hidden:
				out.append(MAP_DIR + "/" + file)
		file = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _ready() -> void:
	var first: Button = null
	for path in map_paths():
		var map: Resource = load(path)
		var button := Button.new()
		button.text = String(map.display_name).to_upper()
		button.custom_minimum_size = Vector2(0, 44)
		button.pressed.connect(_on_map.bind(path))
		%MapButtons.add_child(button)
		if first == null:
			first = button
	first.grab_focus()
	%BackButton.pressed.connect(_on_back)


func _on_map(map_path: String) -> void:
	MatchSession.map_path = map_path
	get_tree().change_scene_to_file("res://scenes/menus/mode_select.tscn")


func _on_back() -> void:
	get_tree().change_scene_to_file(MECH_SELECT)

