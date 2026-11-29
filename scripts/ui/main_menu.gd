extends Control
## Main menu (S20 match flow): FIGHT opens mech select; QUIT exits.
## S38: SPECTATE runs the same flow as AI vs AI; REPLAYS opens the replay
## viewer. Controller-navigable: the first button grabs focus and the
## default ui_* joypad bindings walk the buttons.

const MECH_SELECT := "res://scenes/menus/mech_select.tscn"
const REPLAY_VIEWER := "res://scenes/menus/replay_viewer.tscn"
const TUTORIAL := "res://scenes/main/tutorial.tscn"


func _ready() -> void:
	%FightButton.pressed.connect(_on_fight)
	%TutorialButton.pressed.connect(_on_tutorial)
	%SpectateButton.pressed.connect(_on_spectate)
	%ReplaysButton.pressed.connect(_on_replays)
	%QuitButton.pressed.connect(func(): get_tree().quit())
	%FightButton.grab_focus()


## FIGHT clears the spectator flag — the menu entry point owns the mode.
func _on_fight() -> void:
	Fx.play("click")
	MatchSession.spectator = false
	get_tree().change_scene_to_file(MECH_SELECT)


## SPECTATE (S38): the selects now name AI 1's chassis/map/mode; the battle
## runs AI vs AI while the player watches.
func _on_spectate() -> void:
	Fx.play("click")
	MatchSession.spectator = true
	get_tree().change_scene_to_file(MECH_SELECT)


## TUTORIAL (S46): the scripted lessons scene.
func _on_tutorial() -> void:
	Fx.play("click")
	MatchSession.spectator = false
	get_tree().change_scene_to_file(TUTORIAL)


## REPLAYS (S38): scrub recorded matches.
func _on_replays() -> void:
	Fx.play("click")
	get_tree().change_scene_to_file(REPLAY_VIEWER)
