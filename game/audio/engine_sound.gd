class_name EngineSound
extends Node3D
## One running engine: a soft and a hard-pulling recording of the same motor,
## both at 3000 rpm, blended by the throttle and pitched by the rpm.

const REFERENCE_RPM: float = 3000.0

var _soft: AudioStreamPlayer3D
var _hard: AudioStreamPlayer3D
var _load: float = 0.0


static func create(family: StringName) -> EngineSound:
	var engine := EngineSound.new()
	engine.name = "EngineSound"
	var id := StringName("engine_%s" % family)
	if SoundBank.takes(id).is_empty():
		id = &"engine_sedan"
	engine._soft = Sound.attach_loop(id, engine, -4.0)
	engine._hard = Sound.attach_loop(StringName("%s_load" % id), engine, -60.0)
	return engine


func set_state(rpm: float, throttle: float) -> void:
	_load = lerpf(_load, clampf(throttle, 0.0, 1.0), 0.12)
	var pitch := clampf(rpm / REFERENCE_RPM, 0.28, 2.8)
	var base: float = SoundBank.mix(&"engine_sedan")[1]
	_soft.pitch_scale = pitch
	_hard.pitch_scale = pitch
	_soft.volume_db = base + linear_to_db(maxf(0.75 - _load * 0.45, 0.001))
	_hard.volume_db = base + linear_to_db(maxf(_load * 0.95, 0.001))
