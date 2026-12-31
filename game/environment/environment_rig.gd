class_name EnvironmentRig
extends Node3D
## Sun, moon, sky, fog, exposure and post-processing of a running session,
## driven by Clock and Weather. Owns the water, rain, effects and ambient life
## nodes. Light values come from LightModel, switches from QualityProfile.

const SKY_SHADER: Shader = preload("res://environment/sky/sky.gdshader")
## Seconds between two evaluations of the light model.
const LIGHT_STEP: float = 0.05
## Clouds ride faster wind than the street.
const CLOUD_WIND: float = 3.2
const CITY_CENTER := Vector2(0.0, 700.0)

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var world_environment: WorldEnvironment
var environment: Environment
var light := LightModel.new()
var dome: CloudDome
var sky_material: ShaderMaterial
var ocean: Ocean
var rain: RainCurtain

var _attributes: CameraAttributesPractical
var _atmosphere: Texture2D
## Materials that include atmosphere.gdshaderinc.
var _sky_readers: Array[ShaderMaterial] = []
var _light_timer: float = 0.0
var _last_hour: float = -1.0
## Displacement of the cloud field by the wind.
var _drift: Vector2 = Vector2.ZERO
var _boil: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	Game.environment_rig = self
	_atmosphere = load("res://environment/sky/atmosphere.exr")
	_build_lights()
	_build_sky()
	_build_environment()
	ocean = Ocean.new()
	ocean.name = "Ocean"
	add_child(ocean)
	rain = RainCurtain.new()
	rain.name = "Rain"
	add_child(rain)
	Settings.changed.connect(_on_setting_changed)
	apply_quality()
	refresh()


## Recomputes everything now (time skip, instant weather, first frame).
func refresh() -> void:
	_light_timer = 0.0
	_update_light()
	dome.repaint()


func _process(delta: float) -> void:
	_clock += delta
	_light_timer -= delta
	var hour := Clock.hour()
	if absf(hour - _last_hour) > 0.2:
		refresh()
	elif _light_timer <= 0.0:
		_light_timer = LIGHT_STEP
		_update_light()
	_update_clouds(delta)
	rain.is_dry = ocean.is_submerged
	rain.advance(delta, _eye(), light.horizon_color * 1.3 + Vector3.ONE * 0.02)


## Registers a material that uses atmosphere.gdshaderinc.
func add_sky_reader(material: ShaderMaterial) -> void:
	material.set_shader_parameter("atmosphere_atlas", _atmosphere)
	_sky_readers.append(material)


func apply_quality() -> void:
	var profile := QualityProfile.current()
	var reach: float = Settings.value(&"view_distance")
	for lamp: DirectionalLight3D in [sun, moon]:
		lamp.directional_shadow_mode = profile["shadow_mode"]
		lamp.directional_shadow_max_distance = profile["shadow_distance"] * clampf(reach, 0.5, 1.5)
		lamp.light_angular_distance = profile["sun_size"]
	dome.configure(profile["dome_size"], profile["dome_steps"], profile["dome_light_steps"])
	environment.sky.radiance_size = profile["sky_radiance"]
	_attributes.auto_exposure_enabled = profile["auto_exposure"]
	_apply_screen_effects(profile)


func _apply_screen_effects(profile: Dictionary) -> void:
	var ssao: int = profile["ssao"]
	environment.ssao_enabled = ssao >= 0
	if ssao >= 0:
		RenderingServer.environment_set_ssao_quality(ssao, true, 0.5, 2, 60.0, 260.0)
	var ssil: int = profile["ssil"]
	environment.ssil_enabled = ssil >= 0
	if ssil >= 0:
		RenderingServer.environment_set_ssil_quality(ssil, true, 0.5, 3, 40.0, 160.0)
	var ssr: int = profile["ssr_steps"]
	environment.ssr_enabled = ssr > 0
	environment.ssr_max_steps = maxi(ssr, 1)
	RenderingServer.environment_set_ssr_half_size(QualityProfile.level() < 3)
	environment.sdfgi_enabled = profile["sdfgi"]
	RenderingServer.gi_set_use_half_resolution(true)
	var froxels: Vector2i = profile["volumetric"]
	environment.volumetric_fog_enabled = froxels.x > 0
	if froxels.x > 0:
		RenderingServer.environment_set_volumetric_fog_volume_size(froxels.x, froxels.y)
	RenderingServer.environment_glow_set_use_bicubic_upscale(QualityProfile.level() >= 3)


func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	for lamp: DirectionalLight3D in [sun, moon]:
		lamp.shadow_enabled = true
		lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		lamp.shadow_bias = 0.04
		lamp.shadow_normal_bias = 1.4
		lamp.shadow_blur = 1.1
		lamp.directional_shadow_split_1 = 0.055
		lamp.directional_shadow_split_2 = 0.16
		lamp.directional_shadow_split_3 = 0.42
		lamp.directional_shadow_blend_splits = true
		lamp.directional_shadow_fade_start = 0.82
		lamp.directional_shadow_pancake_size = 60.0
		add_child(lamp)


func _build_sky() -> void:
	dome = CloudDome.new()
	add_child(dome)
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("moon_map", load("res://environment/sky/moon.png"))
	sky_material.set_shader_parameter("milky_way", load("res://environment/sky/milky_way.png"))
	dome.material.set_shader_parameter("cloud_noise", _load_volume())
	dome.material.set_shader_parameter("cloud_map", load("res://environment/sky/cloud_map.png"))
	add_sky_reader(sky_material)
	add_sky_reader(dome.material)


func _build_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Part of the ambient light is a plain moon blue: streets stay readable
	# on nights without a moon.
	environment.ambient_light_color = Color(0.36, 0.42, 0.56)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.glow_enabled = true
	environment.glow_intensity = 0.42
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.15
	environment.adjustment_enabled = true
	environment.fog_enabled = true
	environment.fog_aerial_perspective = 1.0
	environment.fog_sky_affect = 0.0
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 1.6
	environment.ssao_light_affect = 0.08
	environment.ssil_intensity = 0.8
	environment.ssr_fade_in = 0.1
	environment.ssr_fade_out = 1.6
	environment.sdfgi_use_occlusion = true
	environment.sdfgi_min_cell_size = 0.4
	environment.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	environment.volumetric_fog_length = 180.0
	environment.volumetric_fog_detail_spread = 1.7
	environment.volumetric_fog_anisotropy = 0.55
	environment.volumetric_fog_ambient_inject = 0.35
	environment.volumetric_fog_sky_affect = 0.0
	_attributes = CameraAttributesPractical.new()
	_attributes.auto_exposure_speed = 0.8
	world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	world_environment.camera_attributes = _attributes
	add_child(world_environment)


func _update_light() -> void:
	_last_hour = Clock.hour()
	var gap := 0.5 + 0.5 * sin(_clock * 0.043) * sin(_clock * 0.017 + 1.3)
	light.update(_last_hour, Clock.day, Weather.cloudiness, Weather.rain, Weather.fog, gap)
	_place_lamp(sun, light.sun_direction, light.sun_light)
	_place_lamp(moon, light.moon_direction, light.moon_light)
	_update_sky_uniforms()
	_update_post()


func _place_lamp(lamp: DirectionalLight3D, toward: Vector3, value: Vector3) -> void:
	var energy := LightModel.to_light_energy(value)
	lamp.visible = energy > 0.002
	if not lamp.visible:
		return
	lamp.light_energy = energy
	lamp.light_color = LightModel.to_light_color(value)
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.FORWARD
	lamp.basis = Basis.looking_at(-toward, up)


func _update_sky_uniforms() -> void:
	var haze := clampf(Weather.fog * 0.9 + Weather.rain * 0.55, 0.0, 1.0)
	for material in _sky_readers:
		if material == dome.material and not dome.starts_picture():
			continue
		material.set_shader_parameter("sun_slice", light.sun_slice)
		material.set_shader_parameter("moon_slice", light.moon_slice)
		material.set_shader_parameter("sun_direction", light.sun_direction)
		material.set_shader_parameter("moon_direction", light.moon_direction)
		material.set_shader_parameter("sky_level", light.sky_level)
		material.set_shader_parameter("moon_sky_level", light.moon_sky_level)
		material.set_shader_parameter("haze", haze)
	var bounce := light.sun_light * maxf(light.sun_direction.y, 0.0) * 0.16 + light.sky_color * 0.22
	bounce += light.moon_light * 0.1
	sky_material.set_shader_parameter("ground_color", bounce * Vector3(1.05, 1.0, 0.88))
	sky_material.set_shader_parameter("sun_light", light.sun_light)
	sky_material.set_shader_parameter("moon_light", light.moon_light)
	var stars := (1.0 - smoothstep(-13.0, -6.0, light.sun_elevation)) * (1.0 - haze)
	sky_material.set_shader_parameter("star_level", stars)
	sky_material.set_shader_parameter("star_basis", SunPath.star_basis(_last_hour, Clock.day))
	var eye := _eye()
	var toward := CITY_CENTER - Vector2(eye.x, eye.z)
	var near_city := 1.0 - smoothstep(900.0, 6000.0, toward.length())
	var inside := 1.0 - smoothstep(600.0, 1800.0, toward.length())
	var direction := toward.normalized() * (1.0 - inside)
	sky_material.set_shader_parameter("city_direction", Vector3(direction.x, 0.0, direction.y))
	var glow := Vector3(0.0075, 0.0052, 0.0036) * light.night * lerpf(0.3, 1.0, near_city)
	sky_material.set_shader_parameter("city_glow", glow * (1.0 + Weather.cloudiness * 0.5))


func _update_post() -> void:
	environment.tonemap_exposure = light.exposure
	environment.adjustment_saturation = light.saturation
	environment.adjustment_contrast = light.contrast
	environment.ambient_light_sky_contribution = lerpf(1.0, 0.45, light.night)
	environment.fog_density = light.fog_density
	environment.fog_sun_scatter = 0.05 + 0.12 * light.golden
	environment.volumetric_fog_density = light.volumetric_density
	_tint_water()
	var expected := expected_luminance(light)
	_attributes.auto_exposure_scale = expected
	_attributes.auto_exposure_min_sensitivity = expected / 1.3 * 800.0
	_attributes.auto_exposure_max_sensitivity = expected / 0.72 * 800.0


## Below the surface everything drowns in blue-green within a few metres.
func _tint_water() -> void:
	environment.fog_aerial_perspective = 0.0 if ocean.is_submerged else 1.0
	environment.fog_sky_affect = 1.0 if ocean.is_submerged else 0.0
	if ocean.is_submerged:
		var glow := light.sky_color * 0.7 + light.sun_light * 0.05
		environment.fog_light_color = (
			Color(glow.x * 0.35, glow.y * 1.3, glow.z * 1.35).linear_to_srgb()
		)
		environment.fog_density = 0.075


## Mean luminance of an ordinary view; auto exposure only corrects around it.
static func expected_luminance(model: LightModel) -> float:
	var direct := (model.sun_light + model.moon_light).dot(LightModel.LUMA)
	var sky := model.sky_color.dot(LightModel.LUMA)
	return clampf(sky * 0.75 + direct * 0.16, 0.012, 1.0)


func _update_clouds(delta: float) -> void:
	_drift += Vector2(Weather.wind.x, Weather.wind.z) * CLOUD_WIND * delta
	_boil += delta * 0.0011
	var eye := _eye()
	var offset := Vector2(eye.x, eye.z) - _drift
	if dome.starts_picture():
		_light_dome()
	if dome.advance(offset, _boil):
		sky_material.set_shader_parameter("dome_a", dome.older())
		sky_material.set_shader_parameter("dome_b", dome.newer())
	sky_material.set_shader_parameter("dome_blend", dome.blend)
	sky_material.set_shader_parameter("dome_shift_a", dome.shift_older(offset))
	sky_material.set_shader_parameter("dome_shift_b", dome.shift_newer(offset))
	sky_material.set_shader_parameter("star_time", _clock)
	sky_material.set_shader_parameter("flash", Weather.flash)
	if Weather.flash > 0.0:
		sky_material.set_shader_parameter(
			"flash_direction", eye.direction_to(Weather.bolt_position)
		)


func _light_dome() -> void:
	var overcast := smoothstep(0.6, 1.0, Weather.cloudiness)
	var top := light.sky_color * lerpf(0.95, 1.25, overcast)
	var bottom := light.horizon_color * 0.42 + light.sky_color * 0.3
	bottom *= lerpf(1.0, 0.62, Weather.rain)
	dome.material.set_shader_parameter("light_direction", light.cloud_light_direction)
	dome.material.set_shader_parameter("light_color", light.cloud_light)
	dome.material.set_shader_parameter("ambient_top", top)
	dome.material.set_shader_parameter("ambient_bottom", bottom)
	dome.material.set_shader_parameter("cloud_cover", cover_of(Weather.cloudiness))
	dome.material.set_shader_parameter("cloud_weight", smoothstep(0.75, 1.0, Weather.cloudiness))
	dome.material.set_shader_parameter("cirrus_amount", 0.75 - 0.4 * Weather.cloudiness)


## Weather.cloudiness (how closed the sky feels) -> share of the cloud map.
static func cover_of(cloudiness: float) -> float:
	return clampf(cloudiness * cloudiness * 0.75 + cloudiness * 0.32, 0.0, 1.0)


func _eye() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _load_volume() -> ImageTexture3D:
	var atlas: Image = (load("res://environment/sky/cloud_noise.png") as Texture2D).get_image()
	if atlas.is_compressed():
		atlas.decompress()
	atlas.convert(Image.FORMAT_RGBA8)
	var slices: Array[Image] = []
	for i in 64:
		slices.append(atlas.get_region(Rect2i(i % 8 * 128, i / 8 * 128, 128, 128)))
	var volume := ImageTexture3D.new()
	volume.create(Image.FORMAT_RGBA8, 128, 128, 64, false, slices)
	return volume


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"quality" or key == &"view_distance":
		apply_quality()
		ocean.apply_quality()
		rain.apply_quality()
