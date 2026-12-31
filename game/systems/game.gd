extends Node
## Session registry and state (autoload `Game`): who the player is, which
## world is running, story flags and statistics. Holds references, not logic.

enum State { MENU, LOADING, PLAYING, PAUSED, CUTSCENE }

var state: State = State.MENU
## Set by the owners when they enter the tree; null in menus and unit tests.
var player: Player = null
var world: WorldStreamer = null
var traffic: TrafficManager = null
var population: PopulationManager = null
var environment_rig: EnvironmentRig = null
## Story choices and unlocks. Use flag()/set_flag().
var flags: Dictionary = {}
## Counters shown in the statistics menu. Use add_stat().
var stats: Dictionary = {}


func _ready() -> void:
	SaveSystem.register("game", self)


func _process(delta: float) -> void:
	if state == State.PLAYING:
		add_stat(&"play_seconds", delta)


func is_playing() -> bool:
	return state == State.PLAYING


func flag(key: StringName, fallback: Variant = false) -> Variant:
	return flags.get(key, fallback)


func set_flag(key: StringName, value: Variant = true) -> void:
	flags[key] = value


func add_stat(key: StringName, amount: float = 1.0) -> void:
	stats[key] = float(stats.get(key, 0.0)) + amount


## Pauses or resumes the tree and frees/captures the mouse.
func set_paused(paused: bool) -> void:
	if state != State.PLAYING and state != State.PAUSED:
		return
	state = State.PAUSED if paused else State.PLAYING
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	Events.pause_changed.emit(paused)


func reset_state() -> void:
	flags.clear()
	stats.clear()


func clear_references() -> void:
	player = null
	world = null
	traffic = null
	population = null
	environment_rig = null


func save_data() -> Dictionary:
	return {"flags": flags, "stats": stats}


func load_data(data: Dictionary) -> void:
	flags = data.get("flags", {})
	stats = data.get("stats", {})
