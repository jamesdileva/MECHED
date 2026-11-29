extends "res://tests/test_base.gd"
## S45 game feel / presentation: the Fx sandbox (config + SFX registry), the
## rebuilt blast composition, the camera trauma-shake math, projectile
## trails, and mech fire/hit feedback. All headless-verifiable; the visuals
## themselves are verified by smoke runs + the playtest.

const FX_CONFIG := "res://data/fx/fx_config.tres"
const EXPLOSION := "res://scenes/projectiles/explosion_effect.tscn"
const PROJECTILE := "res://scenes/projectiles/projectile.tscn"
const CAMERA := "res://scripts/core/game_camera.gd"
const MECH := "res://scenes/mechs/mech.tscn"
const EPS := 0.0001

const CORE_SOUNDS: Array = ["shot", "explosion", "hit", "jump", "dash",
		"click", "win"]


func test_fx_config_loads_with_sane_defaults() -> void:
	var cfg: Resource = load(FX_CONFIG)
	assert_true(cfg != null, "fx_config.tres loads")
	assert_true(int(cfg.spark_count) > 0 and int(cfg.smoke_count) > 0
			and int(cfg.debris_count) > 0, "particle counts positive")
	assert_true(float(cfg.ring_duration) > 0.0, "ring takes time")
	assert_true(float(cfg.recoil_radians) > 0.0, "recoil kicks")
	assert_true(float(cfg.shake_per_radius) > 0.0
			and float(cfg.shake_max_offset) > 0.0
			and float(cfg.shake_decay) > 0.0, "shake knobs positive")
	assert_true(float(cfg.sfx_volume) > 0.0 and float(cfg.sfx_volume) <= 1.0,
			"volume in 0..1")


func test_fx_registry_covers_core_sounds() -> void:
	for sound_name in CORE_SOUNDS:
		assert_true(Fx.has_sound(sound_name), "sfx exists: %s" % sound_name)
	assert_true(Fx.has_sound("no_such_sound") == false,
			"unknown names report missing")
	# Playing known and unknown names must never crash (headless no-ops).
	Fx.play("shot")
	Fx.play("no_such_sound")
	Fx.play("explosion", Vector3(1, 2, 3))
	assert_true(true, "play calls survived")


func test_explosion_effect_composes_all_layers() -> void:
	var fx: Node = load(EXPLOSION).instantiate()
	_add_cleanup(fx)
	fx.blast_radius = 3.0
	fx._build()
	assert_true(fx.get_node_or_null("Blast") != null, "flash sphere present")
	assert_true(fx.get_node_or_null("Ring") != null, "shockwave ring present")
	var sparks: Node = fx.get_node_or_null("Sparks")
	assert_true(sparks != null and sparks is CPUParticles3D, "sparks burst")
	assert_equal(int(sparks.amount), int(Fx.config.spark_count),
			"spark count from config")
	var smoke: Node = fx.get_node_or_null("Smoke")
	assert_true(smoke != null and float(smoke.gravity.y) < 0.0,
			"smoke rises (negative gravity)")
	var debris: Node = fx.get_node_or_null("Debris")
	assert_true(debris != null and debris.mesh != null,
			"debris has chunk meshes")
	assert_true(fx.get_node_or_null("BlastLight") != null, "blast light present")


func test_camera_shake_math_is_deterministic() -> void:
	var zero: Vector3 = load(CAMERA).shake_offset(0.0, 1.0, 0.05)
	assert_true(zero.length() < EPS, "no trauma → no offset")
	var full: Vector3 = load(CAMERA).shake_offset(1.0, 1.0, 0.05)
	assert_true(full.length() > EPS, "full trauma → real jitter")
	# Quadratic falloff: trauma 0.25 shakes 16× less than 1.0 (same instant).
	var quarter: Vector3 = load(CAMERA).shake_offset(0.25, 1.0, 0.05)
	assert_true(quarter.length() * 16.0 < full.length() + EPS,
			"shake scales with trauma squared")
	var later: Vector3 = load(CAMERA).shake_offset(1.0, 1.5, 0.05)
	assert_true(later != full, "offset varies over time")
	# Each axis is bounded by the max offset.
	var bounded: Vector3 = load(CAMERA).shake_offset(1.0, 123.4, 0.05)
	assert_true(absf(bounded.x) <= 0.05 + EPS and absf(bounded.y) <= 0.05 + EPS
			and absf(bounded.z) <= 0.05 + EPS, "offset bounded by max_offset")


func test_camera_trauma_clamps_and_is_settable() -> void:
	var camera: Camera3D = load(CAMERA).new()
	_add_cleanup(camera)
	camera.add_trauma(0.4)
	assert_almost_equal(camera.trauma, 0.4, EPS, "trauma accumulates")
	camera.add_trauma(5.0)
	assert_almost_equal(camera.trauma, 1.0, EPS, "trauma clamps at 1")


func test_projectile_has_an_emissive_trail() -> void:
	var projectile: Node = load(PROJECTILE).instantiate()
	_add_cleanup(projectile)
	var trail: Node = projectile.get_node_or_null("Trail")
	assert_true(trail != null and trail is CPUParticles3D, "trail exists")
	assert_true(int(trail.amount) >= 30, "trail leaves a real wake")


func test_mech_feedback_triggers_and_decays() -> void:
	var mech: Node = load(MECH).instantiate()
	_add_cleanup(mech)
	mech.fire_feedback(1.0)
	var full_recoil: float = mech._recoil
	assert_true(full_recoil > 0.0, "recoil kicks on fire")
	mech.fire_feedback(0.0)
	assert_true(mech._recoil < full_recoil, "recoil scales with charge power")
	# The recoil springs back to rest through the feedback tick.
	for i in 10:
		mech._tick_feedback(0.1)
	assert_almost_equal(mech._recoil, 0.0, 0.01, "recoil recovers")
	mech.damage_feedback()
	assert_almost_equal(mech._flash, 0.15, EPS, "hit flash timer set")
	mech._tick_feedback(0.2)
	assert_almost_equal(mech._flash, 0.0, EPS, "hit flash clears")
