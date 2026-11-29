extends Camera3D
## S27 camera system: side-on tactical readability. Goal priority
## (pick_goal): map overview > fresh impact hold > focus node > hold
## position, with exponential smoothing toward the goal. S45 adds the trauma
## shake model: blasts add trauma, it decays exponentially, and the offset
## drives rotation jitter. Pure presentation — it reads match state, never
## writes it.

@export var follow_offset := Vector3(0, 4, 18)
@export var follow_smoothing := 5.0
## Zoomed-out framing for the map overview (frames the full battlefield).
@export var overview_offset := Vector3(0, 10, 42)
## How long the camera holds on a fresh blast before swinging back.
@export var impact_hold_ms := 600
@export var impact_smoothing := 8.0

## Set by the battle scene every frame from the match layer (live shell
## first, else the active mech).
var focus_node: Node3D = null
## {pos: Vector3, at: int, radius: float} — the latest blast, pushed by the
## match layer.
var impact: Dictionary = {}
var overview := false

## Trauma shake (S45): 0..1, added by impacts, decayed every frame. The
## offset amplitude comes from Fx.config.shake_max_offset.
var trauma := 0.0
var _shake_time := 0.0

static func pick_goal(overview: bool, impact_fresh: bool, impact_pos: Vector3,
		has_focus: bool, focus_pos: Vector3, follow_offset: Vector3,
		overview_offset: Vector3, fallback: Vector3) -> Vector3:
	if overview:
		return overview_offset
	if impact_fresh:
		return impact_pos + follow_offset
	if has_focus:
		return focus_pos + follow_offset
	return fallback


## Deterministic trauma→offset mapping (sin mix, no RNG): the same trauma
## and time always produce the same jitter, so headless tests can assert it.
static func shake_offset(trauma: float, t: float, max_offset: float) -> Vector3:
	var power: float = trauma * trauma
	return Vector3(
		max_offset * power * sin(t * 31.7) * sin(t * 13.1 + 1.3),
		max_offset * power * sin(t * 27.3 + 0.7) * sin(t * 17.9 + 2.1),
		max_offset * power * 0.5 * sin(t * 23.9 + 4.2))


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func toggle_overview() -> void:
	overview = not overview


func _impact_fresh() -> bool:
	return impact.has("at") \
			and Time.get_ticks_msec() - int(impact["at"]) <= impact_hold_ms


func _process(delta: float) -> void:
	var has_focus := focus_node != null and is_instance_valid(focus_node)
	var impact_fresh := _impact_fresh()
	var goal := pick_goal(overview, impact_fresh,
			impact.get("pos", global_position), has_focus,
			focus_node.global_position if has_focus else global_position,
			follow_offset, overview_offset, global_position)
	var rate := impact_smoothing if impact_fresh and not overview \
			else follow_smoothing
	global_position = global_position.lerp(goal, 1.0 - exp(-rate * delta))
	_tick_shake(delta)


## Trauma decays exponentially; the offset is a rotation jitter around the
## smoothed pose (the camera's rotation is otherwise never driven).
func _tick_shake(delta: float) -> void:
	trauma = maxf(0.0, trauma - float(Fx.config.shake_decay) * delta * trauma)
	_shake_time += delta
	if trauma <= 0.001:
		rotation = Vector3.ZERO
		return
	rotation = shake_offset(trauma, _shake_time,
			float(Fx.config.shake_max_offset))
