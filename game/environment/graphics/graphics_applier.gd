class_name GraphicsApplier
extends Node
## Applies window and viewport settings (also in menus): vsync, frame limit,
## fullscreen, render scale and anti-aliasing. Child of the Weather autoload,
## because EnvironmentRig only exists while a session runs.

const VIEWPORT_KEYS: Array[StringName] = [&"quality", &"render_scale"]


func _ready() -> void:
	name = "GraphicsApplier"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	Settings.changed.connect(_on_changed)
	_apply_frame_limits()
	_apply_viewport()
	if Settings.value(&"fullscreen"):
		_apply_window()


func _on_changed(key: StringName, _value: Variant) -> void:
	if key == &"fullscreen":
		_apply_window()
	elif key == &"vsync" or key == &"fps_limit":
		_apply_frame_limits()
	elif key in VIEWPORT_KEYS:
		_apply_viewport()


func _apply_window() -> void:
	var wanted := DisplayServer.WINDOW_MODE_WINDOWED
	if Settings.value(&"fullscreen"):
		wanted = DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)


func _apply_frame_limits() -> void:
	var vsync: bool = Settings.value(&"vsync")
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = maxi(int(Settings.value(&"fps_limit")), 0)


func _apply_viewport() -> void:
	var profile := QualityProfile.current()
	var plan := scaling_plan(
		QualityProfile.level(), float(Settings.value(&"render_scale")), profile["temporal"]
	)
	var viewport := get_tree().root
	viewport.scaling_3d_mode = plan["mode"]
	viewport.scaling_3d_scale = plan["scale"]
	var temporal: bool = plan["mode"] == Viewport.SCALING_3D_MODE_FSR2
	# FSR2 is its own anti-aliasing; adding MSAA on top only costs time.
	viewport.msaa_3d = Viewport.MSAA_DISABLED if temporal else profile["msaa"]
	viewport.screen_space_aa = (
		Viewport.SCREEN_SPACE_AA_DISABLED if temporal else profile["screen_aa"]
	)
	viewport.use_debanding = true
	RenderingServer.directional_shadow_atlas_set_size(profile["shadow_atlas"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(profile["shadow_filter"])
	RenderingServer.positional_soft_shadow_filter_set_quality(profile["shadow_filter"])


## Which upscaler to use: below 1.0 FSR2 from "Alta" up, FSR1 on cheap
## profiles; at 1.0 only "Ultra" keeps FSR2, as native anti-aliasing.
static func scaling_plan(level: int, scale: float, temporal: bool) -> Dictionary:
	var clamped := clampf(scale, 0.4, 2.0)
	var mode := Viewport.SCALING_3D_MODE_BILINEAR
	if clamped < 0.995:
		mode = Viewport.SCALING_3D_MODE_FSR2 if level >= 2 else Viewport.SCALING_3D_MODE_FSR
	elif temporal and clamped <= 1.005:
		mode = Viewport.SCALING_3D_MODE_FSR2
	return {"mode": mode, "scale": clamped}
