class_name SoundBank
extends RefCounted
## Finds and mixes the recordings: which files belong to an id, how loud a
## family of sounds is and how far it carries.

const SFX: String = "res://audio/sfx/"
const MUSIC: String = "res://audio/music/"
## Names other modules use for the same recording.
const ALIASES: Dictionary = {
	&"notify": &"ui_notify",
	&"purchase": &"ui_purchase",
	&"camera": &"camera_shutter",
	&"mission_complete": &"mission_done",
	&"mission_failed": &"mission_fail",
	&"siren_police": &"siren",
	&"swim_stroke": &"swim",
}
## Id prefix -> [volume in dB, metres at full volume, metres until silent].
## The first match wins.
const MIX: Array[Array] = [
	["ui_move", -14.0, 4.0, 20.0],
	["ui_", -11.0, 4.0, 20.0],
	["phone", -10.0, 3.0, 18.0],
	["mission", -8.0, 4.0, 20.0],
	["objective", -11.0, 4.0, 20.0],
	["checkpoint", -10.0, 4.0, 20.0],
	["wanted", -8.0, 4.0, 20.0],
	["step_", -9.0, 2.6, 26.0],
	["cloth", -14.0, 2.0, 14.0],
	["pickup", -9.0, 3.0, 18.0],
	["voice_", 0.0, 4.5, 40.0],
	["fire_loop", -2.0, 6.0, 55.0],
	["fire_", 0.0, 22.0, 420.0],
	["explosion", 4.0, 40.0, 700.0],
	["flash_pop", 0.0, 22.0, 300.0],
	["backfire", -4.0, 12.0, 120.0],
	["thunder", 2.0, 400.0, 6000.0],
	["ship_horn", 2.0, 160.0, 2500.0],
	["siren", -6.0, 20.0, 380.0],
	["honk_", -5.0, 11.0, 150.0],
	["horn_", -5.0, 11.0, 150.0],
	["car_alarm", -8.0, 11.0, 120.0],
	["crash_big", 2.0, 15.0, 220.0],
	["crash_", -2.0, 10.0, 140.0],
	["glass_", -5.0, 7.0, 70.0],
	["engine_", -7.0, 6.0, 90.0],
	["skid", -6.0, 8.0, 100.0],
	["gull", -13.0, 18.0, 160.0],
	["dog_bark", -9.0, 10.0, 90.0],
	["", -5.0, 5.0, 60.0],
]

static var _takes: Dictionary = {}
static var _mixes: Dictionary = {}


static func resolve(id: StringName) -> StringName:
	return ALIASES.get(id, id)


## Every recording of an id; empty when there is none.
static func takes(id: StringName) -> Array[AudioStream]:
	var key := resolve(id)
	if not _takes.has(key):
		var list: Array[AudioStream] = []
		var single := "%s%s.wav" % [SFX, key]
		if ResourceLoader.exists(single):
			list.append(load(single))
		var number := 1
		while ResourceLoader.exists("%s%s_%d.wav" % [SFX, key, number]):
			list.append(load("%s%s_%d.wav" % [SFX, key, number]))
			number += 1
		_takes[key] = list
	return _takes[key]


static func mix(id: StringName) -> Array:
	var key := resolve(id)
	if not _mixes.has(key):
		for row in MIX:
			if String(key).begins_with(row[0]):
				_mixes[key] = row
				break
	return _mixes[key]


static func music(track: StringName) -> AudioStream:
	var stream: AudioStreamOggVorbis = load("%s%s.ogg" % [MUSIC, track])
	stream.loop = true
	return stream
