extends Node
## Fx sandbox (S45): the presentation-side autoload, the Balance pattern.
## Systems read Fx.config instead of hardcoded consts, so feel tuning lands
## in data/fx/fx_config.tres without touching FX code. Also owns the SFX
## registry: sounds live as WAVs in res://assets/sfx/ and are played by
## NAME — dropping a wav adds a sound, missing names are ignored silently.

const CONFIG_PATH := "res://data/fx/fx_config.tres"
const SFX_DIR := "res://assets/sfx"

var config: Resource


func _init() -> void:
	config = load("res://scripts/fx/fx_config.gd").new()


func _ready() -> void:
	if ResourceLoader.exists(CONFIG_PATH):
		var loaded: Resource = load(CONFIG_PATH)
		if loaded != null:
			config = loaded


## Whether a sound with this name exists (the registry surface for tests).
func has_sound(sound_name: String) -> bool:
	return ResourceLoader.exists("%s/%s.wav" % [SFX_DIR, sound_name])


## Plays a named sound. With a position it is spatial (added to the current
## scene); without one it plays UI-global. Never crashes on unknown names —
## missing audio must never break gameplay.
func play(sound_name: String, position = null) -> void:
	var stream_path := "%s/%s.wav" % [SFX_DIR, sound_name]
	if not ResourceLoader.exists(stream_path):
		return
	var stream: Resource = load(stream_path)
	if stream == null:
		return
	var volume_db := linear_to_db(clampf(float(config.sfx_volume), 0.0, 1.0))
	if position != null and get_tree() != null \
			and get_tree().current_scene != null:
		var speaker := AudioStreamPlayer3D.new()
		speaker.stream = stream
		speaker.volume_db = volume_db
		speaker.unit_size = 24.0
		get_tree().current_scene.add_child(speaker)
		speaker.global_position = position
		speaker.finished.connect(speaker.queue_free)
		speaker.play()
	else:
		# UI-global playback needs the tree (headless script mode no-ops).
		if not is_inside_tree():
			return
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		speaker.stream = stream
		speaker.volume_db = volume_db
		speaker.finished.connect(speaker.queue_free)
		speaker.play()
