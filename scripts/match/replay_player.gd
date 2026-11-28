extends RefCounted
## S37 replay playback: state reconstruction over a MatchReplay log. A
## viewer (the S38 spectator, a future scrubbing UI) seeks to an event
## index and rebuilds state — health, terrain, positions — without
## re-simulating anything. Pure and headless-testable.
##
## The terrain rebuild applies recorded carves to a CALLER-PROVIDED grid:
## build the map layout into it first (TerrainLayout / map ops), then replay
## the carves on top — the player owns the grid, this class only mutates it.

const MatchReplayScript := preload("res://scripts/match/match_replay.gd")

var meta: Dictionary = {}
var events: Array = []


func load_replay(replay) -> void:
	meta = replay.meta
	events = replay.events


func event_count() -> int:
	return events.size()


## Every event up to and including `index` (the state the world was in the
## instant that event landed).
func _events_through(index: int) -> Array:
	return events.slice(0, mini(index + 1, events.size()))


## Per-entity health at the moment of event `index`. DAMAGE events carry
## health_after; entities nobody damaged stand at their MATCH_START health
## from the meta snapshot.
func rebuild_health_at(index: int) -> Dictionary:
	var health: Dictionary = {}
	var starting: Dictionary = meta.get("starting_health", {})
	for entity_name in starting:
		health[entity_name] = float(starting[entity_name])
	for event in _events_through(index):
		if event["type"] == MatchReplayScript.TYPE_DAMAGE:
			health[event["data"]["entity"]] = float(event["data"]["health_after"])
	return health


## Applies every terrain carve through `index` to `grid` (the caller builds
## the map layout into it first) and returns it — the battlefield as it
## stood at that moment.
func rebuild_terrain_at(index: int, grid) -> RefCounted:
	for event in _events_through(index):
		if event["type"] == MatchReplayScript.TYPE_TERRAIN:
			var pos: Vector3 = event["data"]["position"]
			grid.destroy_circle(Vector2(pos.x, pos.y), float(event["data"]["radius"]))
	return grid


## The last positions sample at or before `index` (entity name → Vector3).
func positions_at(index: int) -> Dictionary:
	var i := mini(index, events.size() - 1)
	while i >= 0:
		if events[i]["type"] == MatchReplayScript.TYPE_POSITIONS:
			return events[i]["data"]
		i -= 1
	return {}


## Cumulative damage per entity through `index`.
func damage_totals_at(index: int) -> Dictionary:
	var totals: Dictionary = {}
	for event in _events_through(index):
		if event["type"] == MatchReplayScript.TYPE_DAMAGE:
			var entity: String = event["data"]["entity"]
			totals[entity] = totals.get(entity, 0.0) + float(event["data"]["amount"])
	return totals


## Every shot through `index`, in firing order ({entity, weapon, power,
## angle, origin}).
func shots_through(index: int) -> Array:
	var out: Array = []
	for event in _events_through(index):
		if event["type"] == MatchReplayScript.TYPE_SHOT:
			out.append(event["data"])
	return out


## The winner at `index` ("" while the match is still undecided there).
func winner_at(index: int) -> String:
	var winner := ""
	for event in _events_through(index):
		if event["type"] == MatchReplayScript.TYPE_WINNER:
			winner = String(event["data"]["winner"])
	return winner
