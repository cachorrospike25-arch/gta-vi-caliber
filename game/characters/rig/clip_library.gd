class_name ClipLibrary
extends Resource
## Every movement of one body, sampled into bone rotations. Written by
## tools/characters/export_clips.py; a clip is unpacked on its first use.


class Clip:
	extends RefCounted
	var name: StringName
	var length := 1.0
	var loop := false
	## Intervals between samples; there is one more frame than that.
	var steps := 1
	## One rotation per bone (skeleton order), frame after frame.
	var turns: Array[Quaternion] = []
	## Hip position relative to the bind pose, one per frame.
	var root := PackedVector3Array()


const UNIT := 1.0 / 32767.0
const TURN_BYTES := 8

static var _libraries: Dictionary = {}

## Bone names in the order of the data.
@export var bones := PackedStringArray()
## Clip name -> [first byte, frames, seconds, loop, bones that move].
@export var table: Dictionary = {}
## Metres (degrees for turns on the spot) per cycle of the cyclic clips.
@export var strides: Dictionary = {}
@export var data := PackedByteArray()

var _clips: Dictionary = {}
## Data order -> bone index of the skeleton.
var _order := PackedInt32Array()


static func of(body: StringName) -> ClipLibrary:
	if not _libraries.has(body):
		var library: ClipLibrary = load(CharacterParts.FOLDER + "%s_motion.tres" % body)
		library._map_bones(CharacterParts.bone_names(body))
		_libraries[body] = library
	return _libraries[body]


func has_clip(name: StringName) -> bool:
	return table.has(String(name))


func clip(name: StringName) -> Clip:
	var found: Clip = _clips.get(name)
	if found == null:
		found = _unpack(name)
		_clips[name] = found
	return found


func stride(name: StringName) -> float:
	return strides.get(String(name), 1.0)


func length_of(name: StringName) -> float:
	return table[String(name)][2]


func _map_bones(skeleton_names: PackedStringArray) -> void:
	_order.resize(bones.size())
	for i in bones.size():
		_order[i] = skeleton_names.find(bones[i])


func _unpack(name: StringName) -> Clip:
	var entry: Array = table[String(name)]
	var result := Clip.new()
	result.name = name
	result.length = entry[2]
	result.loop = entry[3]
	var frames: int = entry[1]
	var moving: PackedByteArray = entry[4]
	result.steps = frames - 1
	var at: int = entry[0]
	var count := bones.size()
	var first: Array[Quaternion] = []
	first.resize(count)
	for i in count:
		first[_order[i]] = _turn(at)
		at += TURN_BYTES
	for frame in frames:
		result.turns.append_array(first)
		for bone in moving:
			result.turns[frame * count + _order[bone]] = _turn(at)
			at += TURN_BYTES
	result.root = data.slice(at, at + frames * 12).to_vector3_array()
	return result


func _turn(at: int) -> Quaternion:
	return (
		Quaternion(
			data.decode_s16(at) * UNIT,
			data.decode_s16(at + 2) * UNIT,
			data.decode_s16(at + 4) * UNIT,
			data.decode_s16(at + 6) * UNIT
		)
		. normalized()
	)
