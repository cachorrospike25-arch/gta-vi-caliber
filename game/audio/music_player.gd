class_name MusicPlayer
extends Node
## Two decks that cross-fade. In free roam the music comes and goes; in a
## vehicle the radio takes over; chases and missions decide for themselves.

const FADE_SECONDS: float = 2.2
## Free roam: seconds of music, then seconds of just the town.
const PLAY_SECONDS: float = 95.0
const REST_SECONDS: float = 110.0
const SILENT_DB: float = -60.0
const LEVELS: Dictionary = {
	&"menu": -4.0,
	&"explore": -11.0,
	&"explore_night": -11.0,
	&"mission": -9.0,
	&"chase": -8.0,
}
const RADIO_DB: float = -8.0

var track: StringName = &""

var _decks: Array[AudioStreamPlayer] = []
var _active: int = 0
var _levels: Array[float] = [SILENT_DB, SILENT_DB]
var _cycle: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var deck := AudioStreamPlayer.new()
		deck.bus = &"Music"
		deck.volume_db = SILENT_DB
		add_child(deck)
		_decks.append(deck)


func _process(delta: float) -> void:
	for i in 2:
		var deck := _decks[i]
		if not deck.playing:
			continue
		var speed := (0.0 - SILENT_DB) / FADE_SECONDS * delta
		# Falls slowly at first, so the change is heard as a blend.
		deck.volume_db = move_toward(deck.volume_db, _levels[i], speed)
		if deck.volume_db <= SILENT_DB + 0.5 and _levels[i] == SILENT_DB:
			deck.stop()


## What should play for this state and radio station ("" for none).
func follow(state: StringName, station: StringName, delta: float) -> void:
	var wanted := state
	if state in [&"menu", &"mission", &"chase"]:
		_cycle = 0.0
	elif station != &"":
		wanted = station
	elif state == &"explore":
		_cycle = fmod(_cycle + delta, PLAY_SECONDS + REST_SECONDS)
		wanted = &"" if _cycle > PLAY_SECONDS else &"explore"
		if wanted == &"explore" and Clock.is_night():
			wanted = &"explore_night"
	else:
		wanted = &""
	if wanted != track:
		change(wanted)


func change(new_track: StringName) -> void:
	track = new_track
	_levels[_active] = SILENT_DB
	if track == &"":
		return
	_active = 1 - _active
	var deck := _decks[_active]
	deck.stream = SoundBank.music(track)
	deck.volume_db = -30.0
	_levels[_active] = LEVELS.get(track, RADIO_DB)
	deck.play()
