class_name DialogueScript
extends RefCounted
## Parser of the screenplay format used by every conversation of the game.
##
##   # chegada                       scene id, prefixed with the mission id
##   // note for writers             ignored
##   @act taina wave                 stage direction: act, shot, wait, sound
##   taina happy: Olha quem veio.    speaker, optional mood, line
##     continuation of the line      indented lines are joined
##   [caetano=aliado] ravi: Oi.      only when the condition holds
##   - Aceitar {caetano=aliado} -> sim      choice: sets flags, jumps
##   - [rep:hill>=10] Pedir ajuda -> ajuda  choice behind a condition
##   = sim                           label
##   -> fim                          jump ("fim" always ends the scene)

const MOODS: Array[String] = ["neutral", "happy", "angry", "scared", "sad", "surprised", "pain"]
const END: StringName = &"fim"

static var _line: RegEx = null
static var _choice: RegEx = null


## Scene id -> array of entries. Entry kinds: "line" (speaker, mood, text,
## if, choices), "label", "jump", "stage" (words).
static func parse(source: String, prefix: String = "") -> Dictionary:
	_prepare()
	var scenes: Dictionary = {}
	var current: Array = []
	for raw in source.split("\n"):
		var text := raw.strip_edges()
		if text.is_empty() or text.begins_with("//"):
			continue
		if raw.begins_with("  ") or raw.begins_with("\t"):
			_continue_line(current, text)
			continue
		if text.begins_with("# "):
			current = []
			var scene_name := text.substr(2).strip_edges()
			scenes[StringName(prefix + "." + scene_name if prefix else scene_name)] = current
			continue
		var entry := _parse_entry(text, current)
		if not entry.is_empty():
			current.append(entry)
	return scenes


## Seconds a line stays on screen when nobody presses anything.
static func reading_time(text: String) -> float:
	return clampf(1.1 + text.length() / 17.0, 1.8, 9.0)


static func _prepare() -> void:
	if _line != null:
		return
	_line = RegEx.create_from_string(
		"^(?:\\[([^\\]]+)\\]\\s*)?([a-z_0-9]+)(?:\\s+([a-z]+))?:\\s+(.+)$"
	)
	_choice = RegEx.create_from_string(
		"^-\\s+(?:\\[([^\\]]+)\\]\\s*)?(.+?)(?:\\s*\\{([^}]*)\\})?(?:\\s*->\\s*([a-z_0-9]+))?$"
	)


static func _continue_line(current: Array, text: String) -> void:
	if current.is_empty():
		push_error("dialogue: continuation without a line: %s" % text)
		return
	var last: Dictionary = current[-1]
	if last["kind"] != "line":
		push_error("dialogue: continuation after a %s: %s" % [last["kind"], text])
	elif not last["choices"].is_empty():
		last["choices"][-1]["text"] += " " + text
	else:
		last["text"] += " " + text


static func _parse_entry(text: String, current: Array) -> Dictionary:
	if text.begins_with("="):
		return {"kind": "label", "name": StringName(text.substr(1).strip_edges())}
	if text.begins_with("->"):
		return {"kind": "jump", "to": StringName(text.substr(2).strip_edges())}
	if text.begins_with("@"):
		return {"kind": "stage", "words": text.substr(1).split(" ", false)}
	if text.begins_with("- "):
		_add_choice(text, current)
		return {}
	var found := _line.search(text)
	if found == null:
		push_error("dialogue: cannot read line: %s" % text)
		return {}
	var mood := found.get_string(3)
	return {
		"kind": "line",
		"if": found.get_string(1),
		"speaker": StringName(found.get_string(2)),
		"mood": StringName(mood if not mood.is_empty() else "neutral"),
		"text": found.get_string(4),
		"choices": [],
	}


static func _add_choice(text: String, current: Array) -> void:
	var found := _choice.search(text)
	if found == null or current.is_empty() or current[-1]["kind"] != "line":
		push_error("dialogue: choice without a question: %s" % text)
		return
	var choice := {
		"if": found.get_string(1),
		"text": found.get_string(2),
		"set": parse_flags(found.get_string(3)),
		"to": StringName(found.get_string(4)),
	}
	(current[-1]["choices"] as Array).append(choice)


## "caetano=aliado, livre" -> {&"caetano": &"aliado", &"livre": true}
static func parse_flags(source: String) -> Dictionary:
	var result: Dictionary = {}
	for part in source.split(",", false):
		var key := StringName(part.get_slice("=", 0).strip_edges())
		if part.contains("="):
			var value := part.get_slice("=", 1).strip_edges()
			result[key] = value.to_int() if value.is_valid_int() else StringName(value)
		else:
			result[key] = true
	return result
