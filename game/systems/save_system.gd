extends Node
## Reliable save/load (autoload `SaveSystem`).
##
## Any object can take part: `SaveSystem.register("key", obj)` where obj has
## `save_data() -> Dictionary` and `load_data(data: Dictionary)`. Only plain
## Variant data is allowed (numbers, strings, vectors, arrays, dictionaries).
## Writes go to a temp file, are re-read to verify, then swapped in; the
## previous save is kept as .bak and used when the main file is damaged.

const VERSION: int = 1
const SAVE_DIR: String = "user://saves"
const AUTOSAVE_SLOT: String = "auto"
const AUTOSAVE_SECONDS: float = 120.0

## Turned on by Main while a session is running.
var autosave_enabled: bool = false

var _participants: Dictionary = {}
## Data for participants that register after a load (streamed-in modules).
var _pending: Dictionary = {}
var _autosave_timer: float = 0.0


func _process(delta: float) -> void:
	if not autosave_enabled:
		return
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_SECONDS:
		save(AUTOSAVE_SLOT)


func register(key: String, participant: Object) -> void:
	_participants[key] = participant
	if _pending.has(key):
		participant.call("load_data", _pending[key])
		_pending.erase(key)


func unregister(key: String) -> void:
	_participants.erase(key)


## New session: every participant with reset_state() returns to defaults.
func reset_all() -> void:
	_pending.clear()
	for key: String in _participants:
		var participant: Variant = _participants[key]
		if is_instance_valid(participant) and participant.has_method("reset_state"):
			participant.call("reset_state")


func has_save(slot: String = AUTOSAVE_SLOT) -> bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot) + ".bak")


func save(slot: String = AUTOSAVE_SLOT) -> bool:
	_autosave_timer = 0.0
	var payload := {"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "data": {}}
	for key: String in _participants:
		var participant: Variant = _participants[key]
		if is_instance_valid(participant):
			payload["data"][key] = participant.call("save_data")
	if not _write_verified(_path(slot), payload):
		return false
	Events.game_saved.emit(slot)
	return true


func load_slot(slot: String = AUTOSAVE_SLOT) -> bool:
	var payload := read_payload(slot)
	if payload.is_empty():
		return false
	_pending = (payload["data"] as Dictionary).duplicate(true)
	for key: String in _pending.keys():
		var participant: Variant = _participants.get(key)
		if is_instance_valid(participant):
			participant.call("load_data", _pending[key])
			_pending.erase(key)
	_autosave_timer = 0.0
	Events.game_loaded.emit(slot)
	return true


## Reads a slot without applying it (menus show date/time from it).
func read_payload(slot: String) -> Dictionary:
	for candidate: String in [_path(slot), _path(slot) + ".bak"]:
		var payload := _read(candidate)
		if not payload.is_empty():
			return payload
	return {}


func delete_slot(slot: String) -> void:
	for candidate: String in [_path(slot), _path(slot) + ".bak"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)


func _path(slot: String) -> String:
	return "%s/%s.sav" % [SAVE_DIR, slot.validate_filename()]


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 40:
		return {}
	var checksum := file.get_buffer(32)
	var body := file.get_buffer(file.get_length() - 32)
	if _digest(body) != checksum:
		push_warning("save file is damaged: %s" % path)
		return {}
	var payload: Variant = bytes_to_var(body)
	if payload is Dictionary and payload.get("version", 0) == VERSION and payload.has("data"):
		return payload
	return {}


func _write_verified(path: String, payload: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var body := var_to_bytes(payload)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("cannot write save: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_buffer(_digest(body))
	file.store_buffer(body)
	file.close()
	if _read(temp).is_empty():
		push_error("save verification failed")
		return false
	if not _read(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(temp, path) == OK


func _digest(body: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(body)
	return context.finish()
