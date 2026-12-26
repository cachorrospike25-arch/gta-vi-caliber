extends Node
## Dev tool: renders one PNG of the running game from any camera.
##   xvfb-run ... godot --path game res://dev/capture.tscn -- \
##     --pos=x,y,z --look=x,y,z [--hour=14] [--weather=rain] [--wait=60]
##     [--out=/path.png] [--size=960x540] [--full] [--ground]
## --ground: pos.y/look.y are metres above the terrain. --full also spawns
## player, population, traffic and police (default: world + environment).

var _options: Dictionary = {
	"pos": "1100,2,1625", "look": "1100,2,1700", "hour": "14", "weather": "clear", "wait": "40"
}


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var size := String(_options.get("size", "960x540")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	MapLayout.ensure_built()
	PoiCatalog.all()
	Clock.set_hour(float(_options["hour"]))
	Weather.set_weather(StringName(_options["weather"]), true)
	var world := WorldStreamer.new()
	add_child(world)
	add_child(EnvironmentRig.new())
	var camera := Camera3D.new()
	camera.far = 6000.0
	add_child(camera)
	camera.global_position = _point("pos")
	camera.look_at(_point("look"))
	world.focus = camera
	if _options.has("full"):
		var player: Player = load("res://characters/player/player.tscn").instantiate()
		add_child(player)
		player.set_control_enabled(false)
		player.teleport(_point("pos") + Vector3(0, 0.5, 0))
	await world.prepare_area(camera.global_position)
	if _options.has("full"):
		add_child(PopulationManager.new())
		add_child(TrafficManager.new())
		add_child(PoliceDirector.new())
	Game.state = Game.State.PLAYING
	camera.make_current()
	for _i in int(_options["wait"]):
		await get_tree().process_frame
	camera.make_current()
	await RenderingServer.frame_post_draw
	var path: String = _options.get("out", "user://capture.png")
	get_viewport().get_texture().get_image().save_png(path)
	print("capture: %s (%d fps)" % [path, Engine.get_frames_per_second()])
	get_tree().quit()


func _point(key: String) -> Vector3:
	var parts := String(_options[key]).split(",")
	var point := Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	if _options.has("ground"):
		point.y += MapLayout.height_at(point.x, point.z)
	return point
