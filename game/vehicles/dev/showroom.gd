extends Node3D
## Dev tool: contact sheets of vehicles in neutral light, one row per
## vehicle, one column per view.
##   SCENE=res://vehicles/dev/showroom.tscn tools/shot.sh \
##     --id=marujo_pipa,quilha_rasante --view=front,rear,side,cabin \
##     --cell=480x270 --out=/abs.png [--color=b02020] [--finish=1]
##     [--dents=1] [--dirt=0.8] [--night=1] [--far=1] [--spoiler=id]
## Views: front rear side nose tail cabin open top. `--id=all` shows the fleet.

const VIEWS: Dictionary = {
	"front": [Vector3(3.2, 1.45, -4.9), Vector3(0.0, 0.62, -0.2), 38.0],
	"rear": [Vector3(3.3, 1.6, 4.9), Vector3(0.0, 0.62, 0.2), 38.0],
	"side": [Vector3(8.8, 1.1, 0.0), Vector3(0.0, 0.7, 0.0), 31.0],
	"nose": [Vector3(1.5, 1.05, -4.1), Vector3(0.15, 0.6, -1.4), 38.0],
	"tail": [Vector3(1.5, 1.15, 4.1), Vector3(0.15, 0.7, 1.4), 38.0],
	"cabin": [Vector3.ZERO, Vector3.ZERO, 78.0],
	"open": [Vector3(-3.9, 1.9, -4.2), Vector3(0.0, 0.7, 0.0), 42.0],
	"top": [Vector3(3.2, 4.6, -4.0), Vector3(0.0, 0.5, 0.0), 40.0],
}

var _options: Dictionary = {"id": "marujo_travessia", "view": "front", "wait": "14"}
var _camera: Camera3D


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var cell := Vector2i(960, 540)
	if _options.has("cell"):
		var numbers := String(_options["cell"]).split("x")
		cell = Vector2i(int(numbers[0]), int(numbers[1]))
	get_window().size = cell
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_light()
	_camera = Camera3D.new()
	_camera.near = 0.03
	add_child(_camera)
	var views := String(_options["view"]).split(",")
	var ids := _wanted()
	var sheet := Image.create(cell.x * views.size(), cell.y * ids.size(), false, Image.FORMAT_RGB8)
	for row in ids.size():
		var visual := _place(ids[row])
		for column in views.size():
			_aim(visual, views[column])
			for i in int(_options["wait"]):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(
				picture, Rect2i(Vector2i.ZERO, cell), Vector2i(column * cell.x, row * cell.y)
			)
		visual.queue_free()
	if _options.has("out"):
		sheet.save_png(_options["out"])
	get_tree().quit()


func _wanted() -> Array[StringName]:
	var ids: Array[StringName] = []
	if _options["id"] == "all":
		for spec in VehicleCatalog.all():
			ids.append(spec.id)
	else:
		for text in String(_options["id"]).split(","):
			ids.append(StringName(text))
	return ids


func _place(id: StringName) -> VehicleVisual:
	var spec := VehicleCatalog.get_spec(id)
	var visual := VehicleVisual.new()
	add_child(visual)
	visual.setup(spec)
	visual.set_near(not _options.has("far"))
	var custom := {"plate": "MAR 4K27"}
	if _options.has("color"):
		custom["color"] = Color.html(_options["color"])
	for key: String in ["finish", "two_tone", "tint"]:
		if _options.has(key):
			custom[key] = float(_options[key])
	if _options.has("spoiler"):
		custom["spoiler"] = StringName(_options["spoiler"])
	VehicleCustomization.dress(visual, spec, custom)
	if _options.has("dirt"):
		visual.set_value(&"wear", Vector4(float(_options["dirt"]), 0.3, 0.0, 0.9))
	if _options.has("dents"):
		_dent(visual, spec.size * 0.5)
	return visual


func _dent(visual: VehicleVisual, half: Vector3) -> void:
	visual.set_dents(
		[
			Vector4(half.x * 0.5, 0.65, -half.z * 0.96, 0.22),
			Vector4(half.x, 0.7, 0.2, 0.12),
			Vector4(0.3, half.y * 1.7, -half.z * 0.2, 0.05)
		]
	)


func _light() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.30, 0.42, 0.60)
	look.sky_horizon_color = Color(0.72, 0.76, 0.80)
	look.ground_bottom_color = Color(0.18, 0.18, 0.18)
	look.ground_horizon_color = Color(0.55, 0.55, 0.54)
	sky.sky_material = look
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ssao_enabled = true
	environment.glow_enabled = true
	var night := _options.has("night")
	environment.background_energy_multiplier = 0.06 if night else 0.9
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, 142.0, 0.0)
	sun.light_energy = 0.05 if night else 1.5
	sun.shadow_enabled = true
	add_child(sun)
	var floor_node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_node.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.30, 0.30)
	material.roughness = 0.85
	floor_node.material_override = material
	add_child(floor_node)


func _aim(visual: VehicleVisual, view_name: String) -> void:
	var view: Array = VIEWS[view_name]
	_camera.fov = view[2]
	var lit := view_name == "cabin" or _options.has("night")
	visual.set_value(&"lamps_a", Vector4(1, 1, 1, 0) if lit else Vector4.ZERO)
	visual.set_value(&"lamps_b", Vector4(0, 1, 1, 1) if lit else Vector4.ZERO)
	visual.set_gauges(Vector4(0.42, 0.55, 0.7, 88.0))
	for part: StringName in [&"door_fl", &"door_rl", &"door_fr", &"bonnet", &"boot"]:
		visual.set_open(part, 0.95 if view_name == "open" else 0.0)
	if view_name == "cabin":
		var eye := visual.model.mark("eye", Vector3(-0.36, 1.15, 0.2))
		_camera.position = eye + Vector3(0.16, 0.02, 0.16)
		_camera.rotation = Vector3(-0.26, -0.12, 0.0)
		return
	var size := visual.spec.size
	var scale_by := maxf(size.z / 4.5, 0.5)
	var tall := lerpf(1.0, scale_by, 0.6) * maxf(size.y / 1.6, 1.0)
	var at: Vector3 = view[0] * Vector3(scale_by, tall, scale_by)
	_camera.position = at
	_camera.look_at(view[1] * Vector3(scale_by, tall, scale_by))
