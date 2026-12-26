extends Node3D
## Photo booth for people. Run with
## SCENE=res://characters/dev/character_stage.tscn tools/shot.sh --out=/abs.png
## [--who=ravi,joana | --random=12 --seed=1 --role=civilian] [--view=body|face|
## back|side] [--walk=1.4] [--action=wave] [--time=0.5] [--strip=8]

const GAP := 0.95

var _options: Dictionary = {}
var _rigs: Array[CharacterRig] = []


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		_options[pair[0]] = pair[1] if pair.size() > 1 else "1"
	RenderingServer.sub_surface_scattering_set_quality(
		RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM
	)
	_light()
	for profile in _profiles():
		var rig := CharacterFactory.create(profile)
		rig.position.x = GAP * _rigs.size() * float(_options.get("gap", "1"))
		if _options.has("turn"):
			rig.rotation.y = deg_to_rad(float(_options["turn"]))
		add_child(rig)
		rig.set_detail(int(_options.get("detail", "0")))
		if _options.has("expression"):
			rig.set_expression(_options["expression"])
		_rigs.append(rig)
	_camera()
	_shoot()


func _profiles() -> Array[CharacterProfile]:
	var result: Array[CharacterProfile] = []
	if _options.has("random"):
		var random := RandomNumberGenerator.new()
		random.seed = int(_options.get("seed", "1"))
		for i in int(_options["random"]):
			var role: StringName = _options.get("role", "civilian")
			result.append(CharacterFactory.random_profile(random, role, random.randf()))
	else:
		for id: String in String(_options.get("who", "ravi")).split(","):
			result.append(CharacterFactory.named_profile(id))
	for profile in result:
		if _options.has("hair"):
			profile.hair_style = _options["hair"]
		if _options.has("beard"):
			profile.facial_hair = _options["beard"]
	return result


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 212, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.42, 0.55, 0.72)
	sky.sky_horizon_color = Color(0.75, 0.79, 0.82)
	sky.ground_bottom_color = Color(0.42, 0.40, 0.37)
	sky.ground_horizon_color = Color(0.70, 0.70, 0.68)
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.05
	environment.ssao_enabled = true
	environment.ssao_radius = 0.4
	world.environment = environment
	add_child(world)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.44, 0.42)
	plane.material = material
	floor_mesh.mesh = plane
	add_child(floor_mesh)


func _camera() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	var middle := Vector3(
		GAP * (_rigs.size() - 1) * 0.5 * float(_options.get("gap", "1")), 0.0, 0.0
	)
	var view: String = _options.get("view", "body")
	var height := 0.9
	var away := 3.0
	var angle := 0.0
	camera.fov = 38.0
	match view:
		"face":
			height = _rigs[0].body_height() - 0.13
			away = 0.95 + 0.9 * (_rigs.size() - 1)
			camera.fov = 24.0
		"bust":
			height = _rigs[0].body_height() - 0.33
			away = 1.7 + 0.8 * (_rigs.size() - 1)
			camera.fov = 30.0
	away = float(
		_options.get("away", str(maxf(away, _rigs.size() * GAP * 0.86 if view == "body" else away)))
	)
	height = float(_options.get("height", str(height)))
	angle = deg_to_rad(float(_options.get("angle", "0")))
	camera.position = middle + Vector3(sin(angle) * away, height, -cos(angle) * away)
	camera.look_at(middle + Vector3(0.0, height, 0.0))
	camera.make_current()


func _shoot() -> void:
	var step := 1.0 / 30.0
	var speed := float(_options.get("walk", "0"))
	var stance: StringName = _options.get("stance", "stand")
	for rig in _rigs:
		rig.set_process(false)
		if _options.has("action"):
			rig.play_action(_options["action"])
	var strip := int(_options.get("strip", "0"))
	var start := float(_options.get("time", "0.5"))
	var clock := 0.0
	while clock < start:
		clock += step
		_advance(step, speed, stance)
	var images: Array[Image] = []
	var gap := float(_options.get("step", "0.125"))
	for i in maxi(strip, 1):
		for _frame in 3 if i > 0 else 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		images.append(get_viewport().get_texture().get_image())
		var passed := 0.0
		while passed < gap and strip > 0:
			passed += step
			_advance(step, speed, stance)
	_save(images)
	get_tree().quit()


func _advance(step: float, speed: float, stance: StringName) -> void:
	for rig in _rigs:
		rig.set_locomotion(speed, stance, float(_options.get("turning", "0")))
		if _options.has("aim"):
			rig.set_aim(1.0, float(_options.get("pitch", "0")), _options["aim"])
		rig._process(step)


func _save(images: Array[Image]) -> void:
	var size := images[0].get_size()
	var crop := int(_options.get("crop", str(size.x)))
	var sheet := Image.create(crop * images.size(), size.y, false, Image.FORMAT_RGB8)
	for i in images.size():
		images[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(
			images[i], Rect2i((size.x - crop) / 2, 0, crop, size.y), Vector2i(crop * i, 0)
		)
	sheet.save_png(_options.get("out", "user://stage.png"))
