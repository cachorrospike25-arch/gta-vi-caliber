extends Node3D
## Dev tool: many environment screenshots in one run, on a light stand-in for
## the world (EnvTestSet).
##   SCENE=res://environment/dev/env_shots.tscn tools/shot.sh --out=/abs/dir \
##     [--places=beach,city,forest,sea] [--hours=6,9,12,17.5,18.5,22] \
##     [--weathers=clear] [--size=640x360] [--frames=10] [--quality=2] \
##     [--pos=x,y,z --look=x,y,z]

const PLACES: Dictionary = {
	"beach": [Vector3(-60, 3.4, 2236), Vector3(-260, 3.0, 2300)],
	"west": [Vector3(300, 4.0, 2250), Vector3(0, 6.0, 2262)],
	"shore": [Vector3(40, 9.0, 2215), Vector3(20, 0.0, 2300)],
	"sea": [Vector3(0, 5.0, 3100), Vector3(-400, 4.0, 3600)],
	"city": [Vector3(4, 6.8, 640), Vector3(6, 9.5, 560)],
	"forest": [Vector3(1700, 2.2, -1500), Vector3(1760, 4.0, -1580)],
	"port": [Vector3(1500, 16.0, 2440), Vector3(1700, 6.0, 2330)],
	"lake": [Vector3(2150, 38.0, -1640), Vector3(2150, 34.0, -1850)],
	"hill": [Vector3(-768, 110.0, 40), Vector3(-500, 60.0, 1400)],
	"up": [Vector3(0, 8.0, 2200), Vector3(-300, 260.0, 2300)],
	"moon": [Vector3(0, 5.0, 2250), Vector3(260, 60.0, 2420)],
	"under": [Vector3(0, -3.0, 2320), Vector3(30, -4.2, 2380)],
}

var _options: Dictionary = {
	"places": "beach",
	"hours": "14",
	"weathers": "clear",
	"size": "640x360",
	"frames": "10",
	"quality": "2",
	"out": "/tmp"
}


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var size := String(_options["size"]).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	Settings.set_value(&"quality", int(_options["quality"]))
	MapLayout.ensure_built()
	Clock.running = false
	var rig := EnvironmentRig.new()
	add_child(rig)
	var camera := Camera3D.new()
	camera.far = 7000.0
	camera.fov = float(_options.get("fov", "65"))
	add_child(camera)
	for place: String in String(_options["places"]).split(","):
		var stage := EnvTestSet.new()
		stage.build(place, PLACES[place][0])
		add_child(stage)
		camera.global_position = _grounded(place, PLACES[place][0])
		camera.look_at(_grounded(place, PLACES[place][1]))
		if _options.has("pos"):
			camera.global_position = _vector(_options["pos"])
			camera.look_at(_vector(_options["look"]))
		for weather: String in String(_options["weathers"]).split(","):
			for hour: String in String(_options["hours"]).split(","):
				await _shoot(rig, place, weather, hour)
		stage.queue_free()
	get_tree().quit()


func _vector(text: String) -> Vector3:
	var parts := text.split(",")
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func _shoot(rig: EnvironmentRig, place: String, weather: String, hour: String) -> void:
	Clock.set_hour(float(hour))
	Weather.set_weather(StringName(weather), true)
	rig.refresh()
	var start := Time.get_ticks_msec()
	for _i in int(_options["frames"]):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s_%s.png" % [_options["out"], place, weather, hour]
	get_viewport().get_texture().get_image().save_png(path)
	print("shot %s %d ms" % [path.get_file(), Time.get_ticks_msec() - start])


func _grounded(place: String, point: Vector3) -> Vector3:
	if place == "forest":
		point.y += MapLayout.height_at(point.x, point.z)
	return point
