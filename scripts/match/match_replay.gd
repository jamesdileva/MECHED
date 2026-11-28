extends RefCounted
## S37 Match Replay: the event log a match records into. Physics is
## nondeterministic (knockback arcs, float drift), so replay is
## event-sourced — we record what happened and rebuild state from events
## (replay_player.gd), never re-simulate inputs. Pure and headless-testable.
##
## Event grammar (type → data):
##   turn     — {active, wind}          (start of each turn)
##   positions — {entity: Vector3}      (sampled at each turn start)
##   shot     — {entity, weapon, power, angle, origin}
##   impact   — {position, radius}
##   terrain  — {position, radius}      (world-space carve)
##   damage   — {entity, amount, source, health_after}
##   ability  — {entity, ability}
##   winner   — {winner}
##
## The match-start snapshot (entities, seed, map/mode, difficulty,
## personality, starting health, loadouts) lives in `meta`, not in events —
## reconstruction reads it as the state at event index -1.

const REPLAY_VERSION := 1
## Replay files live under user://replays/ (auto-saved when a match ends
## in-tree; loadable by a future viewer UI).
const REPLAY_DIR := "user://replays"

const TYPE_TURN := "turn"
const TYPE_POSITIONS := "positions"
const TYPE_SHOT := "shot"
const TYPE_IMPACT := "impact"
const TYPE_TERRAIN := "terrain"
const TYPE_DAMAGE := "damage"
const TYPE_ABILITY := "ability"
const TYPE_WINNER := "winner"

var meta: Dictionary = {}
var events: Array = []


## Opens a fresh log with the match-start snapshot. The seed is stored as a
## string: JSON numbers are float64 and would silently round a uint64 seed.
func begin(p_meta: Dictionary) -> void:
	meta = p_meta.duplicate(true)
	events.clear()


## Appends an event stamped with its turn and a sequential index.
func record(type: String, data: Dictionary, turn: int) -> Dictionary:
	var event := {"i": events.size(), "turn": turn, "type": type, "data": data}
	events.append(event)
	return event


func events_of_type(type: String) -> Array:
	var out: Array = []
	for event in events:
		if event["type"] == type:
			out.append(event)
	return out


## Per-entity damage totals over the whole log (the debugging surface).
func damage_totals() -> Dictionary:
	var totals: Dictionary = {}
	for event in events_of_type(TYPE_DAMAGE):
		var entity: String = event["data"]["entity"]
		totals[entity] = totals.get(entity, 0.0) + float(event["data"]["amount"])
	return totals


func winner() -> String:
	var winner_events := events_of_type(TYPE_WINNER)
	return String(winner_events[winner_events.size() - 1]["data"]["winner"]) \
			if not winner_events.is_empty() else ""


## JSON-safe snapshot. Vectors and Colors are Godot-only, so the payload is
## serialized with var_to_str and re-parsed with str_to_var on load — exact
## round-trips without per-field packing.
func to_dict() -> Dictionary:
	return {
		"version": REPLAY_VERSION,
		"meta": var_to_str(meta),
		"events": var_to_str(events),
	}


func from_dict(data: Dictionary) -> void:
	meta = str_to_var(String(data.get("meta", "{}"))) if data.has("meta") else {}
	events = str_to_var(String(data.get("events", "[]"))) if data.has("events") else []


static func default_path() -> String:
	return "%s/match_%d.json" % [REPLAY_DIR, Time.get_unix_time_from_system()]


func save_replay(path: String) -> bool:
	# The target directory is created on demand — a missing user://replays/
	# must never fail a save.
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict()))
	file.close()
	return true


static func load_replay(path: String) -> RefCounted:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return null
	var replay: RefCounted = load("res://scripts/match/match_replay.gd").new()
	replay.from_dict(parsed)
	return replay
