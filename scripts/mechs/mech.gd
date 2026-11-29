extends CharacterBody3D
## A mech body (S02–S04): physics, facing, aiming, health, respawn.
##
## Movement rules live in the Movement child (mech_movement_controller.gd).
## move_axis / want_jump / aim_axis / charge are driver intent, set externally
## every physics tick by the MatchController (player input today, an AI driver
## later — the same interface). The body never reads input devices itself.
## Health is a synced mirror: MatchState.mech_health is the source of truth
## and the match layer pushes values in via sync_health().

@export var respawn_point := Vector3(0, 3, 0)
## Data-driven identity (architecture.md §8) — applied by the match layer at
## setup; stats below are what the definition pushes in.
@export var definition: Resource
## Blast resistance when no definition is applied.
@export var mass := 1.0

const KILL_PLANE_Y := -10.0
const FACING_DEADZONE := 0.1
const AIM_SPEED_DEG := 70.0
const AIM_MIN_DEG := -10.0
const AIM_MAX_DEG := 90.0

## Driver intent, set externally each physics tick by the match layer.
var move_axis := 0.0
var want_jump := false
var want_thrust := false
var want_hover := false
var aim_axis := 0.0
var charge := 0.0

## S23 ability state: cooldowns and hold-ability flags are per-mech combat
## timers (documented exception to MatchState purity — they don't outlive the
## mech node and are never part of match reconstruction).
var cooldowns: Dictionary = {}
var brace_timer := 0.0
var brace_mult := 1.0
var evasive_timer := 0.0
var evasive_mult := 1.0
var climbing := false
var hovering := false
var _climb_speed := 3.0

## Barrel elevation in degrees above the horizon (0–90); persists between
## turns like GunBound's angle memory.
var aim_angle := 45.0

## Fire feedback state (S45): barrel recoil (radians, springs back) and the
## hit-flash timer (seconds; the flash material clears at zero).
var _recoil := 0.0
var _flash := 0.0

const HIT_FLASH_S := 0.15
const RECOIL_RECOVER := 6.0

## Bastion's anchor stance (S10): blast-immune but immobile. Toggled by the
## driver; cleared when the turn passes.
var anchored := false

## Health mirror — authoritative value lives in MatchState.mech_health.
var health := 100.0

## Set by the match layer when duplicate chassis names need uniquing (S20:
## both sides picking Standard).
var display_name_override := ""

var _definition: Resource = null

# Typed via get_node rather than a global class reference so headless script
# mode never depends on global class registration.
@onready var _movement: Node = $Movement
@onready var _visual: Node3D = $Visual
@onready var _aim_pivot: Node3D = $Visual/AimPivot


func _ready() -> void:
	add_to_group("mech")


func _physics_process(delta: float) -> void:
	aim_angle = clampf(aim_angle - aim_axis * AIM_SPEED_DEG * delta, AIM_MIN_DEG, AIM_MAX_DEG)
	# Recoil (S45) kicks the barrel down from the aim pose, then springs back.
	_aim_pivot.rotation.z = deg_to_rad(aim_angle) - _recoil
	_tick_ability_timers(delta)
	_tick_feedback(delta)
	if climbing:
		# Wall cling: gravity off, steady climb up the wall face.
		velocity = Vector3(0.0, _climb_speed, 0.0)
		if is_on_floor():
			climbing = false
	else:
		velocity = _movement.compute_velocity(velocity, move_axis, want_jump, want_thrust,
				want_hover, is_on_floor(), delta)
	move_and_slide()
	position = _movement.clamp_position(position)
	_update_facing(move_axis, delta)
	if should_respawn():
		respawn()
	want_jump = false


## S23 ability timers: cooldowns tick down; brace/evasive windows expire.
func _tick_ability_timers(delta: float) -> void:
	for key in cooldowns.keys():
		cooldowns[key] = cooldowns[key] - delta
		if cooldowns[key] <= 0.0:
			cooldowns.erase(key)
	brace_timer = maxf(0.0, brace_timer - delta)
	evasive_timer = maxf(0.0, evasive_timer - delta)


func is_cooldown_ready(ability_name: String) -> bool:
	return not cooldowns.has(ability_name)


func start_cooldown(ability_name: String, seconds: float) -> void:
	if seconds > 0.0:
		cooldowns[ability_name] = seconds


## Damage taken this tick scales with active defensive windows
## (Armor Brace x0.5, evasive dash x0.25 — multiplicative when both live).
func damage_taken_mult() -> float:
	var mult := 1.0
	if brace_timer > 0.0:
		mult *= brace_mult
	if evasive_timer > 0.0:
		mult *= evasive_mult
	return mult


## Instant ability trigger (toggle/burst mechanics). The match layer gates
## resources and cooldowns; the mech applies the mechanic.
func apply_ability(ability: Resource) -> void:
	match ability.ability_name:
		"anchor":
			anchored = not anchored
		"armor_brace":
			brace_timer = ability.duration
			brace_mult = ability.param
		"dash", "air_dash":
			var movement: Node = _movement if _movement != null 					else get_node_or_null("Movement")
			if movement != null and ability.ability_name == "dash":
				velocity.x = movement.dash_velocity(facing()).x
			else:
				# Air dash carries its own speed (the chassis may have none).
				velocity.x = facing() * ability.param
			if ability.duration > 0.0:
				evasive_timer = ability.duration
				evasive_mult = ability.param


## Hold-ability state while the input is held and resources last. The driver
## calls this every tick; release_ability ends the hold.
func hold_ability(ability: Resource) -> void:
	match ability.ability_name:
		"wall_climb":
			climbing = true
			_climb_speed = ability.param
		"hover":
			hovering = true


func release_ability(ability: Resource) -> void:
	match ability.ability_name:
		"wall_climb":
			climbing = false
		"hover":
			hovering = false


func release_all_abilities() -> void:
	climbing = false
	hovering = false


## Pushes a MechDefinition's stats into the body and movement controller.
## Uses get_node_or_null so it works on detached instances (headless tests).
func apply_definition(def: Resource) -> void:
	if def == null:
		return
	_definition = def
	mass = def.mass
	var mv: Node = get_node_or_null("Movement")
	if mv != null:
		mv.max_speed = def.max_speed
		mv.acceleration = def.acceleration
		mv.jump_velocity = def.jump_velocity
		mv.dash_speed = def.dash_speed
		mv.thrust_accel = def.jetpack_thrust if def.jetpack_fuel > 0.0 else 0.0


func can_dash() -> bool:
	return _definition != null and _definition.dash_speed > 0.0


func dash_cost() -> float:
	return _definition.dash_cost if _definition != null else 25.0


func can_thrust() -> bool:
	return _definition != null and _definition.jetpack_fuel > 0.0


## The chassis's ability resources (S23; empty for ability-less chassis).
func abilities() -> Array:
	return _definition.abilities if _definition != null else []


func fuel_burn() -> float:
	return _definition.jetpack_burn if _definition != null else 0.0


func display_name() -> String:
	if display_name_override != "":
		return display_name_override
	return _definition.display_name if _definition != null else String(name)


func _update_facing(axis: float, delta: float) -> void:
	if absf(axis) < FACING_DEADZONE:
		return
	var target_yaw := 0.0 if axis > 0.0 else PI
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))


## +1 when facing right (+X), -1 when facing left. Used to sign the launch
## vector; aim_angle itself is always 0–90 above the horizon.
func facing() -> float:
	var visual: Node3D = _visual if _visual != null else get_node_or_null("Visual")
	if visual == null:
		return 1.0
	return -1.0 if visual.rotation.y > PI * 0.5 else 1.0


## Walk-speed reference for the match layer's energy accounting (the controller
## spends requested distance = |axis| × this × dt). Falls back to the node
## lookup like the other movement accesses — detached instances (headless
## tests) have no @onready movement node and cost no energy.
func max_speed() -> float:
	var movement: Node = _movement if _movement != null else get_node_or_null("Movement")
	return movement.max_speed if movement != null else 0.0


## Map-driven movement bounds (S21): the definition's limits replace the
## controller defaults.
func apply_map_bounds(map_definition: Resource) -> void:
	if map_definition == null:
		return
	_movement.bounds_min_x = map_definition.bounds_min_x
	_movement.bounds_max_x = map_definition.bounds_max_x


## Balance sandbox (S24): per-match global tuning applied to the movement
## controller (gravity from Balance; speed scaled onto the chassis value).
func apply_balance(cfg: Resource) -> void:
	if cfg == null:
		return
	# get_node_or_null so detached instances work in headless tests.
	var movement: Node = _movement if _movement != null else get_node_or_null("Movement")
	if movement == null:
		return
	movement.gravity = cfg.gravity
	movement.max_speed = cfg.move_speed_mult * movement.max_speed


func sync_health(value: float) -> void:
	health = value


## Fire feedback (S45): barrel recoil (kicks with charge power, springs back
## through _tick_feedback) plus a one-shot muzzle flash. Presentation only —
## the match layer calls this from the shared release path.
func fire_feedback(power: float) -> void:
	_recoil = float(Fx.config.recoil_radians) * clampf(power, 0.0, 1.0)
	var visual: Node3D = _visual if _visual != null else get_node_or_null("Visual")
	if visual == null or not is_inside_tree():
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.75, 0.35)
	flash.light_energy = 3.5
	flash.omni_range = 4.0
	flash.shadow_enabled = false
	visual.add_child(flash)
	flash.position = visual.get_node("AimPivot/Muzzle").position
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.1)
	tween.tween_callback(flash.queue_free)


## Hit flash (S45): the body glows white briefly when damaged; _tick_feedback
## clears it. Detached (headless) instances track the timer only.
func damage_feedback() -> void:
	_flash = HIT_FLASH_S
	var visual: Node3D = _visual if _visual != null else get_node_or_null("Visual")
	if visual == null:
		return
	var body: MeshInstance3D = visual.get_node_or_null("Body")
	if body == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.8)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.6)
	mat.emission_energy_multiplier = 2.0
	body.material_override = mat


## Decays recoil and the hit-flash timer; the flash material clears when the
## timer runs out. Headless-testable directly (no tree needed).
func _tick_feedback(delta: float) -> void:
	_recoil = maxf(0.0, _recoil - RECOIL_RECOVER * delta * (_recoil + 0.05))
	if _flash <= 0.0:
		return
	_flash -= delta
	if _flash <= 0.0:
		_flash = 0.0
		var visual: Node3D = _visual if _visual != null else get_node_or_null("Visual")
		if visual != null:
			var body: MeshInstance3D = visual.get_node_or_null("Body")
			if body != null:
				body.material_override = null


func should_respawn() -> bool:
	return position.y < KILL_PLANE_Y


func respawn() -> void:
	position = respawn_point
	velocity = Vector3.ZERO
