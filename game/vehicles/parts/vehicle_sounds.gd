class_name VehicleSounds
extends RefCounted
## Loops and one-shots of one vehicle. Loops only exist near the camera. Ids
## belong to the audio module; unknown ids are silent.

const LOOP_RANGE: float = 60.0
const HORN_GAP: float = 0.6

var vehicle: Vehicle

var _engine: Node = null
var _layered: bool = false
var _skid: AudioStreamPlayer3D = null
var _wind: AudioStreamPlayer3D = null
var _siren: AudioStreamPlayer3D = null
var _tried: bool = false
var _horn_left: float = 0.0


func _init(owner: Vehicle) -> void:
	vehicle = owner


func update(delta: float, near: bool, running: bool) -> void:
	_horn_left = maxf(_horn_left - delta, 0.0)
	if near and running and not _tried:
		_start()
	elif _tried and not (near and running):
		silence()
	if _engine != null and is_instance_valid(_engine):
		_run_engine()
	if _skid != null:
		_skid.volume_db = linear_to_db(maxf(vehicle.slide() * 0.8, 0.001))
		_skid.pitch_scale = 0.85 + vehicle.slide() * 0.25
	if _wind != null:
		var rush := clampf(vehicle.linear_velocity.length() / 70.0, 0.0, 1.0)
		_wind.volume_db = linear_to_db(maxf(rush * rush * 0.7, 0.001))


func _start() -> void:
	_tried = true
	var family: StringName = vehicle.spec.build.get("engine", &"sedan")
	_layered = Sound.has_method(&"attach_engine")
	if _layered:
		_engine = Sound.call(&"attach_engine", family, vehicle)
	else:
		_engine = Sound.attach_loop(StringName("engine_%s" % family), vehicle, -14.0)
	_skid = Sound.attach_loop(&"skid", vehicle, -60.0)
	if vehicle.driven_by_player():
		Sound.play_at(&"engine_start", vehicle.global_position, -4.0)
		_wind = Sound.attach_loop(&"wind_loop", vehicle, -60.0)


func _run_engine() -> void:
	var pull := vehicle.controls.throttle
	if _layered:
		_engine.call(&"set_state", vehicle.rpm, pull)
		return
	var loop := _engine as AudioStreamPlayer3D
	loop.pitch_scale = clampf(vehicle.rpm / 3000.0, 0.3, 2.6)
	loop.volume_db = lerpf(-15.0, -4.0, clampf(vehicle.rpm_ratio() * 0.6 + pull * 0.5, 0.0, 1.0))


func silence() -> void:
	for loop: Node in [_engine, _skid, _wind]:
		if loop != null and is_instance_valid(loop):
			loop.queue_free()
	_engine = null
	_skid = null
	_wind = null
	_tried = false


func set_siren(on: bool) -> void:
	if on and _siren == null:
		var id: StringName = vehicle.spec.build.get("siren", &"siren_police")
		_siren = Sound.attach_loop(id, vehicle, 0.0)
	elif not on and _siren != null:
		if is_instance_valid(_siren):
			_siren.queue_free()
		_siren = null


func horn() -> void:
	if _horn_left > 0.0:
		return
	_horn_left = HORN_GAP
	var kind: StringName = vehicle.spec.build.get("horn", &"sedan")
	kind = vehicle.customization.get("horn", kind)
	Sound.play_at(StringName("honk_%s" % kind), vehicle.global_position + Vector3.UP, 0.0)


func gear() -> void:
	if vehicle.driven_by_player():
		Sound.play_at(&"gear_shift", vehicle.global_position + Vector3.UP * 0.6, -10.0)
