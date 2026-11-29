extends RefCounted
## S46 tutorial step machine (pure): the eight roadmap lessons, in order.
## The tutorial scene samples OBSERVED facts every frame and this script
## derives which steps are complete — thresholds live here so they are
## headless-testable and tunable without touching the scene.
##
## Facts (all optional, missing = not yet observed):
##   move_delta_m         — furthest horizontal distance from the spawn
##   aim_delta_deg        — largest |change| in barrel angle so far
##   shot_fired           — a SHOT event in the match's replay log (S37)
##   carved_events        — TERRAIN carve events in the replay log
##   fuel_spent           — jetpack fuel consumed so far (m/s² tank units)
##   dash_used            — an ABILITY event named dash/air_dash (replay)
##   dummy_displacement_m — how far the blast has shoved the dummy
##   in_position_zone     — the player stands in the positioning zone

const STEPS: Array = [
	{"id": "move", "title": "MOVE",
		"prompt": "Walk with A / D (or the left stick). Cover some ground."},
	{"id": "aim", "title": "AIM",
		"prompt": "Raise or lower your barrel with W / S (or the right stick)."},
	{"id": "fire", "title": "FIRE",
		"prompt": "Hold the fire key (Enter / RT) to charge, release to launch."},
	{"id": "terrain", "title": "DESTROY TERRAIN",
		"prompt": "Shoot the wall or the ground ahead and blow a crater — terrain is a weapon."},
	{"id": "mobility", "title": "USE MOBILITY",
		"prompt": "Jump with Space, then HOLD Space in the air for jetpack thrust."},
	{"id": "ability", "title": "USE MECH ABILITY",
		"prompt": "Dash with Shift (X on pad). Dashing beats walking — and gravity."},
	{"id": "knockback", "title": "KNOCKBACK",
		"prompt": "Don't shoot the dummy — shoot the GROUND beside it and let the blast shove it."},
	{"id": "position", "title": "POSITIONING",
		"prompt": "Stand in the marked zone. Cover, high ground and edges win turns without a shot."},
]

## Completion thresholds (tuned here, not in the scene).
const MOVE_MIN_M := 3.0
const AIM_MIN_DEG := 8.0
const THRUST_MIN_FUEL := 1.0
const SHOVE_MIN_M := 1.5

## The tutorial's message (roadmap S46) — shown on completion.
const FINAL_LINE := "TUTORIAL COMPLETE — you don't always need to shoot the enemy to win the turn."


static func step_count() -> int:
	return STEPS.size()


static func step_title(index: int) -> String:
	return String(STEPS[index]["title"])


static func step_prompt(index: int) -> String:
	return String(STEPS[index]["prompt"])


## Derives per-step completion from the observed facts. Pure — tests feed
## synthetic fact dicts.
static func evaluate(facts: Dictionary) -> Dictionary:
	return {
		"move": float(facts.get("move_delta_m", 0.0)) >= MOVE_MIN_M,
		"aim": absf(float(facts.get("aim_delta_deg", 0.0))) >= AIM_MIN_DEG,
		"fire": bool(facts.get("shot_fired", false)),
		"terrain": int(facts.get("carved_events", 0)) > 0,
		"mobility": float(facts.get("fuel_spent", 0.0)) >= THRUST_MIN_FUEL,
		"ability": bool(facts.get("dash_used", false)),
		"knockback": float(facts.get("dummy_displacement_m", 0.0)) >= SHOVE_MIN_M,
		"position": bool(facts.get("in_position_zone", false)),
	}


## The first step still incomplete (0..count-1), or step_count() when every
## lesson is done.
static func first_incomplete(facts: Dictionary) -> int:
	var done := evaluate(facts)
	for i in STEPS.size():
		if not bool(done[String(STEPS[i]["id"])]):
			return i
	return STEPS.size()


## The tutorial's match pacing: long turns, zero wind (aiming must not fight
## RNG), otherwise the shipped balance. Pure over the injected base config.
static func tutorial_balance(base: Resource) -> Resource:
	var cfg: Resource = base.duplicate()
	cfg.turn_time = 60.0
	cfg.wind_max = 0.0
	return cfg
