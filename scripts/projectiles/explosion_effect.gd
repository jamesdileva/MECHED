extends Node3D
## Blast presentation (S45): flash + shockwave ring + sparks + smoke +
## debris + a fading light, all one-shot and self-expiring. Gameplay damage
## is applied by the match layer — this node is pure presentation. Counts and
## durations come from Fx.config (data/fx/fx_config.tres); `_build` is
## callable detached so headless tests can verify the composition.

@export var blast_radius := 2.5
@export var duration := 0.4

var _built := false


func _ready() -> void:
	_build()


## Tweens need the tree; detached headless builds skip visual animation.
func _safe_tween() -> Tween:
	return create_tween() if is_inside_tree() else null


## Composes the whole effect. Safe to call twice (tests call it detached
## where _ready never fires; live spawns go through _ready).
func _build() -> void:
	if _built:
		return
	_built = true
	var cfg: Resource = Fx.config
	_build_flash()
	_build_ring(float(cfg.ring_duration))
	_build_burst("Sparks", int(cfg.spark_count), Color(1.0, 0.62, 0.2),
			blast_radius * 2.2, blast_radius * 6.0, 0.55)
	_build_burst("Smoke", int(cfg.smoke_count), Color(0.45, 0.42, 0.4),
			blast_radius * 0.8, blast_radius * 1.2, 1.6, -1.5)
	_build_burst("Debris", int(cfg.debris_count), Color(0.28, 0.22, 0.16),
			blast_radius * 1.4, blast_radius * 5.0, 1.1, 0.0, 0.35)
	_build_light()


## The existing flash: the blast sphere swells then fades.
func _build_flash() -> void:
	var blast: MeshInstance3D = $Blast
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.62, 0.2, 0.85)
	blast.material_override = mat
	blast.scale = Vector3.ONE * 0.25
	# Blast mesh is a unit-diameter sphere, so the final scale is 2 * radius.
	var tween := _safe_tween()
	if tween == null:
		return
	tween.tween_property(blast, "scale", Vector3.ONE * blast_radius * 2.0, duration * 0.6)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration * 0.4)


## Shockwave: a torus racing outward along the ground plane, fading to zero.
func _build_ring(ring_duration: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.5, 0.55)
	torus.material = mat
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	ring.mesh = torus
	add_child(ring)
	ring.name = "Ring"
	ring.scale = Vector3(0.2, 0.35, 0.2)
	ring.rotation.x = PI / 2.0
	var tween := _safe_tween()
	if tween == null:
		return
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(blast_radius * 2.0, 0.35,
			blast_radius * 2.0), ring_duration)
	tween.tween_property(mat, "albedo_color:a", 0.0, ring_duration)


## One-shot particle burst (sparks/smoke/debris share the shape: emit in a
## sphere, initial velocity range, gravity direction, lifetime). Rise pulls
## upward for smoke; chunk_size gives debris visible bodies.
func _build_burst(node_name: String, count: int, color: Color, spread: float,
		velocity: float, lifetime: float, rise := 0.0, chunk_size := 0.0) -> void:
	var burst := CPUParticles3D.new()
	burst.name = node_name
	burst.emitting = true
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = maxi(count, 1)
	burst.lifetime = lifetime
	burst.direction = Vector3(0, 1, 0)
	burst.spread = 180.0
	burst.initial_velocity_min = velocity * 0.4
	burst.initial_velocity_max = velocity
	burst.gravity = Vector3(0, rise, 0)
	burst.emission_sphere_radius = maxf(spread * 0.15, 0.2)
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.45 if node_name == "Smoke" else 0.9
	if chunk_size > 0.0:
		var chunk := BoxMesh.new()
		chunk.size = Vector3.ONE * chunk_size
		chunk.material = mat
		burst.mesh = chunk
	else:
		var sphere := SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		sphere.material = mat
		burst.mesh = sphere
	add_child(burst)


## The blast light: bright orange spike that fades with the flash.
func _build_light() -> void:
	var light := OmniLight3D.new()
	light.name = "BlastLight"
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 6.0
	light.omni_range = blast_radius * 5.0
	light.shadow_enabled = false
	add_child(light)
	var tween := _safe_tween()
	if tween == null:
		return
	tween.tween_property(light, "light_energy", 0.0, duration)
	# The effect self-expires after the longest-lived part (smoke). Detached
	# builds (headless checks) have no tree — the caller frees them.
	if is_inside_tree():
		get_tree().create_timer(4.0).timeout.connect(queue_free)
