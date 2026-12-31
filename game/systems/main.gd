class_name Main
extends Node
## Boot and session flow: menu -> loading -> playing -> menu.
## Creates every module's root node in a fixed order; modules find each other
## through Game and Events, never through node paths.
##
## Test hooks: `godot --path game -- --autostart` skips the menu; `--report`
## prints when the session is playable, plays for a while and closes the game
## like the window button does (used by tools/export.sh).

const START_POI: StringName = &"home_workshop"
const PLAYER_SCENE: PackedScene = preload("res://characters/player/player.tscn")

const REPORT_SECONDS: float = 12.0

var _session: Node3D = null

@onready var _interface: InterfaceRoot = $Interface


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_interface.new_game_requested.connect(start_session.bind(true))
	_interface.continue_requested.connect(start_session.bind(false))
	_interface.quit_to_menu_requested.connect(end_session)
	_interface.abandon_requested.connect(end_session.bind(false))
	Sound.set_music(&"menu")
	if "--autostart" in OS.get_cmdline_user_args():
		start_session.call_deferred(true)


func start_session(is_new_game: bool) -> void:
	if Game.state != Game.State.MENU:
		return
	Game.state = Game.State.LOADING
	_interface.show_loading(0.0)
	await get_tree().process_frame
	MapLayout.ensure_built()
	PoiCatalog.all()
	SaveSystem.reset_all()
	_session = Node3D.new()
	_session.name = "Session"
	_session.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_session)
	var world := WorldStreamer.new()
	_session.add_child(world)
	_session.add_child(EnvironmentRig.new())
	_interface.show_loading(0.2)
	await get_tree().process_frame

	var player: Player = PLAYER_SCENE.instantiate()
	player.set_control_enabled(false)
	_session.add_child(player)
	var start := PoiCatalog.get_poi(START_POI)
	player.teleport(start["pos"] + start["facing"] * 2.5, _yaw_of(start["facing"]))
	var loaded := not is_new_game and SaveSystem.load_slot()
	world.focus = player
	_interface.show_loading(0.4)
	await world.prepare_area(player.global_position)
	_interface.show_loading(0.8)

	_session.add_child(PopulationManager.new())
	_session.add_child(TrafficManager.new())
	_session.add_child(PoliceDirector.new())
	_session.add_child(AudioRig.new())
	_session.add_child(RegionTracker.new())
	_session.add_child(ServicePoints.new())
	await get_tree().process_frame

	player.snap_to_ground()
	player.set_control_enabled(true)
	Clock.running = true
	SaveSystem.autosave_enabled = true
	Game.state = Game.State.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_interface.show_game()
	Sound.set_music(&"explore")
	Events.game_started.emit(not loaded)
	Missions.begin_session(not loaded)
	if "--report" in OS.get_cmdline_user_args():
		print("session: playing at %s" % player.global_position)
		get_tree().create_timer(REPORT_SECONDS).timeout.connect(quit_game)


func end_session(keeps_progress: bool = true) -> void:
	if _session == null:
		return
	if keeps_progress:
		SaveSystem.save()
	SaveSystem.autosave_enabled = false
	Clock.running = false
	get_tree().paused = false
	Game.state = Game.State.MENU
	Game.clear_references()
	_session.queue_free()
	_session = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_interface.show_main_menu()
	Sound.set_music(&"menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Saves, takes the session apart while the engine still runs, then leaves.
func quit_game() -> void:
	if _session != null and Game.state != Game.State.LOADING:
		end_session()
	elif _session != null:
		_session.queue_free()
		_session = null
	for _i in 4:
		await get_tree().process_frame
	if "--report" in OS.get_cmdline_user_args():
		print("session: closed")
	get_tree().quit()


func _yaw_of(facing: Vector3) -> float:
	return atan2(-facing.x, -facing.z)
