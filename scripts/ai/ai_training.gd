extends RefCounted
## S47 Beginner AI / training: three demonstration opponents, one mechanic
## each — Movement (positioning), Terrain (terrain attacks), Jetpack (aerial
## positioning). A training profile bundles an S18-shaped difficulty dict
## (predictable: no aim noise, focused candidates), S36-shaped personality
## weights that exaggerate the mechanic, the chassis that shows it best, and
## an `aerial` flag enabling the driver's jetpack traversal. The controller
## swaps them in when MatchSession.ai_mode is set; an empty mode means
## competitive play (difficulty + personality as chosen).

const MODES := {
	"Movement": {
		"name": "Movement",
		"chassis": "res://data/mechs/strider.tres",
		"aerial": false,
		"difficulty": {
			"name": "Movement demo",
			"angles": [45.0],
			"powers": [0.75],
			"aim_noise_deg": 0.0,
			"positioning": true,
			"positioning_step": 1.0,
			"terrain_aware": false,
			"uses_anchor": false,
		},
		"weights": {
			"shot_weight": 0.6,
			"position_weight": 2.5,
			"terrain_weight": 0.5,
			"knockback_weight": 0.5,
			"walk_cost_weight": 0.4,
		},
	},
	"Terrain": {
		"name": "Terrain",
		"chassis": "res://data/mechs/bastion.tres",
		"aerial": false,
		"difficulty": {
			"name": "Terrain demo",
			"angles": [30.0, 45.0, 60.0],
			"powers": [0.5, 0.75, 1.0],
			"aim_noise_deg": 0.0,
			"positioning": true,
			"positioning_step": 2.0,
			"terrain_aware": true,
			"uses_anchor": true,
		},
		"weights": {
			"shot_weight": 0.7,
			"position_weight": 0.8,
			"terrain_weight": 2.5,
			"knockback_weight": 1.8,
			"walk_cost_weight": 1.0,
		},
	},
	"Jetpack": {
		"name": "Jetpack",
		"chassis": "res://data/mechs/wraith.tres",
		"aerial": true,
		"difficulty": {
			"name": "Jetpack demo",
			"angles": [45.0],
			"powers": [0.75],
			"aim_noise_deg": 0.0,
			"positioning": true,
			"positioning_step": 1.0,
			"terrain_aware": true,
			"uses_anchor": false,
		},
		"weights": {
			"shot_weight": 0.8,
			"position_weight": 2.2,
			"terrain_weight": 0.8,
			"knockback_weight": 0.8,
			"walk_cost_weight": 0.6,
		},
	},
}

## The demo's cycle order (menu + tests).
const MODE_ORDER: Array = ["Movement", "Terrain", "Jetpack"]


## Returns a deep copy of the named profile, or {} for unknown/empty modes
## (the caller's signal to keep competitive play).
static func profile_for(mode: String) -> Dictionary:
	var preset: Dictionary = MODES.get(mode, {})
	return preset.duplicate(true) if not preset.is_empty() else {}


## The next mode in the cycle (menu button): OFF → Movement → Terrain →
## Jetpack → OFF.
static func next_mode(current: String) -> String:
	if current == "":
		return MODE_ORDER[0]
	var index: int = MODE_ORDER.find(current)
	if index < 0 or index >= MODE_ORDER.size() - 1:
		return ""
	return String(MODE_ORDER[index + 1])
