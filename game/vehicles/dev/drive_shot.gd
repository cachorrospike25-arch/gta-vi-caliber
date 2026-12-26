extends Node3D
## Dev tool: the player drives a vehicle in the real world, then one picture
## from the vehicle's own camera.
##   SCENE=res://vehicles/dev/drive_shot.tscn tools/shot.sh --at=1100,1625 \
##     --id=marujo_pipa [--yaw=90] [--mode=chase|far|hood|cabin] [--hour=14]
##     [--weather=rain] [--drive=2.0] [--steer=0.3] [--traffic=1] --out=/abs.png

var _options: Dictionary = {
	"at": "1100,1625", "id": "marujo_travessia", "yaw": "0", "mode": "chase", "hour": "15"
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
	Weather.set_weather(StringName(_options.get("weather", "clear")), true)
	var world := WorldStreamer.new()
	add_child(world)
	add_child(EnvironmentRig.new())
	var spot := String(_options["at"]).split(",")
	var at := Vector3(float(spot[0]), 0.0, float(spot[1]))
	at.y = MapLayout.height_at(at.x, at.z)
	var player: Player = load("res://characters/player/player.tscn").instantiate()
	add_child(player)
	player.teleport(at + Vector3(3.0, 0.3, 0.0))
	world.focus = player
	await world.prepare_area(at)
	var traffic := TrafficManager.new()
	add_child(traffic)
	Game.state = Game.State.PLAYING
	var car := traffic.spawn_persistent(
		StringName(_options["id"]), at, deg_to_rad(float(_options["yaw"]))
	)
	for i in 5:
		await get_tree().physics_frame
	VehicleCamera.mode_index = maxi(VehicleCamera.MODES.find(StringName(_options["mode"])), 0)
	player.enter_vehicle(car)
	var ticks := int(float(_options.get("drive", "0")) * 60.0)
	if ticks > 0:
		Input.action_press("throttle")
	for i in ticks:
		if i == ticks / 2 and _options.has("steer"):
			var steer := float(_options["steer"])
			Input.action_press("move_left" if steer > 0.0 else "move_right", absf(steer))
		await get_tree().physics_frame
	for i in int(_options.get("wait", "4")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_options.get("out", "user://drive.png"))
	print("drive shot: %.0f km/h at %s" % [car.speed_kmh(), car.global_position])
	get_tree().quit()
