extends Node
## Cross-scene match configuration (S20 match flow): the menus write, the
## battle scene reads. Autoloaded as MatchSession.

const DEFAULT_CHASSIS := "res://data/mechs/standard_mech.tres"
const DEFAULT_MAP := "res://data/maps/canyon.tres"

var player_chassis := DEFAULT_CHASSIS
var ai_difficulty := "Normal"
var ai_personality := "Opportunist"
## Training demo mode (S47): "" = competitive play (difficulty +
## personality as chosen); "Movement" / "Terrain" / "Jetpack" run the
## teaching AI from ai_training.gd. Cycled on mech select.
var ai_mode := ""
var map_path := DEFAULT_MAP
var mode_path := "res://data/modes/elimination.tres"
## Spectator mode (S38): every entity is AI-driven — the battle runs AI vs AI
## while the player watches. The main menu sets it; the FIGHT path clears it.
var spectator := false
