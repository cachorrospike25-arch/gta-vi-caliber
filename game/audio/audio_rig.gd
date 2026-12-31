class_name AudioRig
extends Node3D
## The air of the island: beds that swell and fade with the place, the hour
## and the weather, and now and then something alive near the listener.

const UPDATE_SECONDS: float = 0.25
const BEDS: Array[StringName] = [
	&"amb_city",
	&"amb_people",
	&"amb_surf",
	&"amb_port",
	&"amb_birds",
	&"amb_crickets",
	&"amb_rain",
	&"amb_wind"
]
const BED_DB: float = -9.0
const SOUND_SPEED: float = 343.0

var _beds: Dictionary = {}
var _wait: float = 0.0
var _life: float = 8.0


func _ready() -> void:
	for id in BEDS:
		var takes := SoundBank.takes(id)
		if takes.is_empty():
			continue
		var player := AudioStreamPlayer.new()
		player.name = String(id).to_pascal_case()
		player.stream = takes[0]
		player.bus = &"Ambience"
		player.volume_db = -60.0
		player.autoplay = true
		add_child(player)
		_beds[id] = player
	Weather.lightning.connect(_on_lightning)


func _process(delta: float) -> void:
	_wait -= delta
	_life -= delta
	if _wait > 0.0:
		return
	_wait = UPDATE_SECONDS
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var levels := levels_at(camera.global_position, Clock.hour())
	var is_closed := Game.player != null and Game.player.is_in_vehicle()
	for id: StringName in _beds:
		var level: float = levels[id] * (0.45 if is_closed and id != &"amb_rain" else 1.0)
		var bed: AudioStreamPlayer = _beds[id]
		var now := db_to_linear(bed.volume_db - BED_DB)
		bed.volume_db = BED_DB + linear_to_db(maxf(move_toward(now, level, 0.06), 0.0001))
		bed.stream_paused = level <= 0.0 and now < 0.002
	if _life <= 0.0:
		_life = randf_range(7.0, 22.0)
		_something_near(camera.global_position, levels)


## How loud each bed is (0..1) at a place and hour.
static func levels_at(at: Vector3, hour: float) -> Dictionary:
	var region := MapLayout.region_at(at.x, at.z)
	var coast := MapLayout.coast_distance(at.x, at.z)
	var day := clampf(minf(hour - 5.0, 19.5 - hour) * 0.7, 0.0, 1.0)
	var height := clampf((at.y - 40.0) / 160.0, 0.0, 1.0)
	var busy: float = region.get("car", 0.0)
	var people: float = region.get("ped", 0.0)
	var green := 1.0 - clampf(maxf(busy, people) * 1.3, 0.0, 1.0)
	return {
		&"amb_city": busy * lerpf(0.4, 0.8, day) * (1.0 - height * 0.6),
		&"amb_people": people * lerpf(0.12, 0.45, day) * (1.0 - height),
		&"amb_surf":
		clampf(1.0 - absf(coast) / 220.0, 0.0, 1.0) * (0.6 + 0.3 * Weather.sea) * (1.0 - height),
		&"amb_port": 0.5 if region["id"] in [&"port", &"industrial"] else 0.0,
		&"amb_birds": day * lerpf(0.15, 0.7, green) * (1.0 - Weather.rain),
		&"amb_crickets": (1.0 - day) * lerpf(0.12, 0.7, green) * (1.0 - Weather.rain),
		&"amb_rain": clampf(Weather.rain * 1.1, 0.0, 1.0),
		&"amb_wind": clampf(Weather.wind.length() / 22.0 + height * 0.6, 0.0, 1.0),
	}


func _something_near(at: Vector3, levels: Dictionary) -> void:
	var spot := at + Vector3(randf_range(-50, 50), randf_range(8, 20), randf_range(-50, 50))
	if levels[&"amb_port"] > 0.0 and randf() < 0.15:
		Sound.play_at(&"ship_horn", spot + Vector3(0, 0, 400))
	elif levels[&"amb_surf"] > 0.15 and levels[&"amb_birds"] > 0.0:
		Sound.play_at(&"gull", spot)
	elif levels[&"amb_people"] > 0.05 and randf() < 0.5:
		Sound.play_at(&"dog_bark", Vector3(spot.x, at.y, spot.z))


## Thunder arrives after the light, darker the further away.
func _on_lightning(strike: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var gap := camera.global_position.distance_to(strike)
	var id := &"thunder" if gap < 1500.0 else &"thunder_far"
	get_tree().create_timer(gap / SOUND_SPEED, false).timeout.connect(
		func() -> void: Sound.play_at(id, strike)
	)
