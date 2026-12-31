extends Node
## Dev tool: plays the real game (Main, new session) and reports on it.
##   SCENE=res://dev/play.tscn tools/shot.sh --out=/abs.png [--at=x,z |
##     --poi=id] [--yaw=deg] [--hour=14] [--weather=rain] [--frames=40]
##     [--drive=spec] [--size=960x540] [--ui=screen_id] [--stars=2]
##     [--skip-story] [--mission=m02]
##     [--quality=0..3]   --ui takes a list: map,inventory,shop:bank_centro
## Headless it prints counts and tick costs instead of a picture:
##   godot --headless --path game res://dev/play.tscn -- --seconds=30

var _options: Dictionary = {"size": "960x540", "frames": "40", "seconds": "0"}
var _main: Main
## How many frames to draw before a picture.
var _drawn: int = 6


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var size := String(_options["size"]).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	if _options.has("quality"):
		Settings.set_value(&"quality", int(_options["quality"]))
	_main = load("res://systems/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	if _options.has("menu"):
		await _wait_frames(int(_options["frames"]))
		if String(_options["menu"]) != "1":
			InterfaceRoot.current().stack.open(StringName(_options["menu"]))
			await _wait_frames(20)
		await _save()
		return
	SaveSystem.autosave_enabled = false
	Missions.auto_start = not _options.has("skip-story")
	get_viewport().disable_3d = true
	_main.start_session(true)
	while Game.state != Game.State.PLAYING:
		await get_tree().process_frame
	SaveSystem.autosave_enabled = false
	if _options.has("hour"):
		Clock.set_hour(float(_options["hour"]))
	if _options.has("weather"):
		Weather.set_weather(StringName(_options["weather"]), true)
	await _go()
	if _options.has("mission"):
		for mission in MissionDb.all():
			if mission["id"] == StringName(_options["mission"]):
				break
			Missions.completed.append(mission["id"])
		Missions.start(StringName(_options["mission"]))
	if _options.has("stars"):
		Police.set_level(int(_options["stars"]))
	if float(_options["seconds"]) > 0.0:
		await _soak(float(_options["seconds"]))
		get_tree().quit()
		return
	await _wait_frames(int(_options["frames"]))
	if _options.has("ui"):
		get_viewport().scaling_3d_scale = 0.3
		_drawn = 2
	for page: String in String(_options.get("ui", "")).split(",", false):
		await _show_page(page)
	await _save()


func _go() -> void:
	var player := Game.player
	var at := player.global_position
	var yaw := player.facing
	if _options.has("poi"):
		var poi := PoiCatalog.get_poi(StringName(_options["poi"]))
		at = poi["pos"] + poi["facing"] * 4.0
		yaw = atan2(poi["facing"].x, poi["facing"].z)
	if _options.has("at"):
		var parts := String(_options["at"]).split(",")
		at = Vector3(float(parts[0]), 0.0, float(parts[1]))
		at.y = MapLayout.height_at(at.x, at.z) + 0.4
	if _options.has("yaw"):
		yaw = deg_to_rad(float(_options["yaw"]))
	await Game.world.prepare_area(at)
	player.teleport(at, yaw)
	player.snap_to_ground()
	if _options.has("drive"):
		var car := Game.traffic.spawn_persistent(StringName(_options["drive"]), at, yaw)
		await _wait_frames(3)
		player.enter_vehicle(car)


## Pages are saved beside --out as <out>_<page>.png.
func _show_page(page: String) -> void:
	var parts := page.split(":")
	var ui := InterfaceRoot.current()
	ui.open(StringName(parts[0]), {"shop": StringName(parts[1])} if parts.size() > 1 else {})
	await _wait_frames(14)
	await RenderingServer.frame_post_draw
	var path := String(_options.get("out", "user://play.png")).trim_suffix(".png")
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path, parts[parts.size() - 1]])
	ui.stack.close_all()
	for i in 12:
		get_viewport().disable_3d = true
		await get_tree().process_frame


func _soak(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	var worst := 0.0
	var frames := 0
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await get_tree().process_frame
		frames += 1
		worst = maxf(worst, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		if frames % 240 == 0:
			_report(worst)
			worst = 0.0


func _report(worst: float) -> void:
	var moving := 0
	for car in Game.traffic.ambient.sim.cars:
		moving += int(car.speed > 1.0)
	var walking := 0
	for npc in Game.population.people:
		walking += int(is_instance_valid(npc) and npc._moving > 0.3)
	print(
		(
			"play: cars %d (%d moving) parked %d loose %d people %d (%d walking) tick max %.1f ms"
			% [
				Game.traffic.ambient.sim.cars.size(),
				moving,
				Game.traffic.parked._taken.size(),
				Game.traffic.ambient.loose.size(),
				Game.population.people.size(),
				walking,
				worst * 1000.0
			]
		)
	)


## Only the last frames are drawn: without a GPU drawing is what costs.
func _wait_frames(count: int) -> void:
	for i in count:
		get_viewport().disable_3d = i < count - _drawn
		await get_tree().process_frame


func _save() -> void:
	if Game.player != null:
		var at := Game.player.global_position
		print("play: player ", at, " state ", Game.player.state_id())
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path: String = _options.get("out", "user://play.png")
		get_viewport().get_texture().get_image().save_png(path)
		print("play: ", path)
	get_tree().quit()
