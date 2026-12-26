class_name Flashlight
extends Node3D
## The deck lantern: a warm spot from the chest that follows the view.

var _player: Player
var _beam: SpotLight3D = SpotLight3D.new()
var _spill: OmniLight3D = OmniLight3D.new()


func setup(player: Player) -> void:
	_player = player
	top_level = true
	_beam.spot_range = 34.0
	_beam.spot_angle = 27.0
	_beam.spot_angle_attenuation = 0.9
	_beam.light_energy = 7.0
	_beam.light_color = Color(1.0, 0.94, 0.82)
	_beam.light_volumetric_fog_energy = 1.4
	_beam.distance_fade_enabled = true
	_beam.distance_fade_begin = 60.0
	add_child(_beam)
	_spill.omni_range = 3.5
	_spill.light_energy = 0.35
	_spill.light_color = _beam.light_color
	add_child(_spill)
	visible = false
	set_process(false)


func is_on() -> bool:
	return visible


func toggle() -> void:
	visible = not visible
	set_process(visible)
	_beam.shadow_enabled = int(Settings.value(&"quality")) >= 1
	Sound.play_at(&"ui_accept", _player.global_position, -8.0)


func _process(delta: float) -> void:
	var view := _player.camera.view_basis()
	var chest := _player.visual.smooth_position() + Vector3.UP * (_player.body.height() * 0.72)
	var at := chest + view.x * 0.18 - view.z * 0.25
	var share := 1.0 - exp(-18.0 * delta)
	var smooth := global_basis.get_rotation_quaternion().slerp(
		view.get_rotation_quaternion(), share
	)
	global_transform = Transform3D(Basis(smooth), at)
