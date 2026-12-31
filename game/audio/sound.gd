extends Node
## Every sound in the game (autoload `Sound`). Ids are the file names under
## res://audio/sfx; all of them are synthesised by
## tools/environment/audio/make_sounds.py. Unknown ids are silent with a
## debug warning, so callers never break. See docs/modules/environment.md.

signal radio_changed(station: String, track: String)

const VOICES: int = 32
const FLAT_VOICES: int = 8
const BUSES: Dictionary = {
	&"Music": &"volume_music",
	&"SFX": &"volume_sfx",
	&"Ambience": &"volume_ambience",
	&"Voice": &"volume_voice",
}
## Name on the dial, what is on, track.
const STATIONS: Array[Array] = [
	["Rádio Maresia", "Forró do Cais", &"radio_forro"],
	["Baile 98", "Som na Laje", &"radio_baile"],
	["Noturna FM", "Farol Apagado", &"explore_night"],
	["Rádio desligado", "", &""],
]
const CALM_REGIONS: Dictionary = {
	&"beach": &"sand",
	&"park": &"grass",
	&"farmland": &"dirt",
	&"forest": &"grass",
	&"mountains": &"dirt",
	&"wilderness": &"grass",
}

var music_state: StringName = &"none"

var _music: MusicPlayer
var _world: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next: int = 0
var _next_flat: int = 0
var _last_take: Dictionary = {}
var _missing: Dictionary = {}
var _station: int = 0
var _is_wanted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: StringName in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		var player := AudioStreamPlayer3D.new()
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		_world.append(player)
	for i in FLAT_VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_flat.append(player)
	_music = MusicPlayer.new()
	add_child(_music)
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: _apply_volumes())
	_apply_volumes()
	Events.wanted_level_changed.connect(_on_wanted_level_changed)
	Events.mission_started.connect(func(_id: StringName) -> void: play(&"mission_start"))


func _process(delta: float) -> void:
	var state := music_state
	if _is_wanted and state in [&"explore", &"mission"]:
		state = &"chase"
	var is_driving := Game.is_playing() and Game.player.is_in_vehicle()
	_music.follow(state, STATIONS[_station][2] if is_driving else &"", delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"radio_next") and Game.is_playing() and Game.player.is_in_vehicle():
		radio_next()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, bool(UiPrefs.read(&"mute_unfocused")))
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)


func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, _level(&"volume_master"))
	for bus: StringName in BUSES:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), _level(BUSES[bus]))


func _level(key: StringName) -> float:
	return linear_to_db(maxf(float(Settings.value(key)), 0.0001))


# --- one-shots ---------------------------------------------------------------


func has_sound(id: StringName) -> bool:
	return not SoundBank.takes(id).is_empty()


## Non-positional effect (interface, notifications).
func play(id: StringName, volume_db: float = 0.0) -> void:
	var stream := _pick(id)
	if stream == null:
		return
	_next_flat = (_next_flat + 1) % FLAT_VOICES
	var player := _flat[_next_flat]
	player.stream = stream
	player.volume_db = volume_db + float(SoundBank.mix(id)[1])
	player.play()


## One-shot at a world position.
func play_at(id: StringName, position: Vector3, volume_db: float = 0.0) -> void:
	var mix := SoundBank.mix(id)
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(position) > float(mix[3]):
		return
	var stream := _pick(id)
	if stream == null:
		return
	var player := _free_voice()
	player.stream = stream
	player.bus = &"Voice" if String(id).begins_with("voice_") else &"SFX"
	player.volume_db = volume_db + float(mix[1])
	player.unit_size = mix[2]
	player.max_distance = mix[3]
	player.pitch_scale = randf_range(0.94, 1.06)
	player.global_position = position
	player.play()


func _pick(id: StringName) -> AudioStream:
	var takes := SoundBank.takes(id)
	if takes.is_empty():
		if OS.is_debug_build() and not _missing.has(id):
			_missing[id] = true
			print_verbose("Sound: no recording for '%s'" % id)
		return null
	# Never the same take twice in a row.
	var take := randi() % takes.size()
	if takes.size() > 1 and take == int(_last_take.get(id, -1)):
		take = (take + 1) % takes.size()
	_last_take[id] = take
	return takes[take]


## A silent voice, or the oldest one.
func _free_voice() -> AudioStreamPlayer3D:
	for i in VOICES:
		var player := _world[(_next + i) % VOICES]
		if not player.playing:
			_next = (_next + i + 1) % VOICES
			return player
	_next = (_next + 1) % VOICES
	return _world[_next]


func footstep(surface: StringName, position: Vector3, loudness: float = 1.0) -> void:
	var id := StringName("step_%s" % surface)
	if not has_sound(id):
		id = &"step_concrete"
	play_at(id, position, linear_to_db(maxf(loudness, 0.01)))


## &"scared", &"angry", &"hello", &"pain"
func voice(mood: StringName, feminine: bool, position: Vector3) -> void:
	play_at(StringName("voice_%s_%s" % [mood, "f" if feminine else "m"]), position)


## What the ground is made of.
func surface_at(position: Vector3, collider: Object = null) -> StringName:
	if collider is Vehicle:
		return &"metal"
	if collider != null and collider.has_meta(&"surface"):
		return collider.get_meta(&"surface")
	if MapLayout.roads().is_on_road(position.x, position.z):
		return &"asphalt"
	var region: StringName = MapLayout.region_at(position.x, position.z)["id"]
	return CALM_REGIONS.get(region, &"concrete")


# --- loops -------------------------------------------------------------------


## Looping emitter attached to a node; returns the player so the caller can
## change pitch_scale/volume_db. Null when the id is unknown.
func attach_loop(id: StringName, parent: Node3D, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var stream := _pick(id)
	if stream == null:
		return null
	var mix := SoundBank.mix(id)
	var player := AudioStreamPlayer3D.new()
	player.name = String(id).to_pascal_case()
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = volume_db + float(mix[1])
	player.unit_size = mix[2]
	player.max_distance = mix[3]
	player.autoplay = true
	parent.add_child(player)
	return player


func attach_engine(family: StringName, parent: Node3D) -> EngineSound:
	var engine := EngineSound.create(family)
	parent.add_child(engine)
	engine.position = Vector3(0, 0.6, 0)
	return engine


# --- music and radio -----------------------------------------------------------


## Music state: &"menu", &"explore", &"mission", &"chase", &"none"
func set_music(state: StringName) -> void:
	music_state = state


func radio_next() -> void:
	_station = (_station + 1) % STATIONS.size()
	play(&"radio_tune")
	radio_changed.emit(radio_station_name(), radio_track_name())
	var text := radio_station_name()
	if radio_track_name() != "":
		text += ": %s" % radio_track_name()
	Events.notify.emit(text, &"info")


func radio_station_name() -> String:
	return STATIONS[_station][0]


func radio_track_name() -> String:
	return STATIONS[_station][1]


func _on_wanted_level_changed(level: int) -> void:
	if level > 0 and not _is_wanted:
		play(&"wanted_up")
	elif level == 0 and _is_wanted:
		play(&"wanted_clear")
	_is_wanted = level > 0
