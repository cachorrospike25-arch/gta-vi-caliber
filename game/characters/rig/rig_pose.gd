class_name RigPose
extends RefCounted
## A body pose being put together: one local rotation per bone and the hip
## offset. Clips are added as weighted sums; `settled` normalises the result.

var turns: Array[Quaternion] = []
var root := Vector3.ZERO

var _bones := 0
var _a := 0
var _b := 0
var _share := 0.0


func _init(bones: int) -> void:
	_bones = bones
	turns.resize(bones)
	turns.fill(Quaternion.IDENTITY)


## Starts a new pose from a clip; a weight below 1 leaves room for `add`.
func lay(clip: ClipLibrary.Clip, time: float, bones: PackedInt32Array, weight: float) -> void:
	root = _seek(clip, time) * weight
	var source := clip.turns
	var a := _a
	var b := _b
	var next := weight * _share
	var keep := weight - next
	if next == 0.0:
		for i: int in bones:
			turns[i] = source[a + i] * keep
		return
	for i: int in bones:
		turns[i] = source[a + i] * keep + source[b + i] * next


## Adds another share to a pose begun with `lay`.
func add(clip: ClipLibrary.Clip, time: float, bones: PackedInt32Array, weight: float) -> void:
	root += _seek(clip, time) * weight
	var source := clip.turns
	var a := _a
	var b := _b
	var next := weight * _share
	var keep := weight - next
	if next == 0.0:
		for i: int in bones:
			turns[i] += source[a + i] * keep
		return
	for i: int in bones:
		turns[i] += source[a + i] * keep + source[b + i] * next


## Replaces a share of the finished pose on some bones.
func cover(clip: ClipLibrary.Clip, time: float, bones: PackedInt32Array, weight: float) -> void:
	_seek(clip, time)
	var source := clip.turns
	var a := _a
	var b := _b
	var keep := 1.0 - _share
	for i: int in bones:
		var wanted := source[a + i] * keep + source[b + i] * _share
		var here := turns[i]
		turns[i] = here * (1.0 - weight) + wanted * (weight if here.dot(wanted) >= 0.0 else -weight)


## Replaces a share of the hip offset (whole-body clips).
func cover_root(clip: ClipLibrary.Clip, time: float, weight: float) -> void:
	root = root.lerp(_seek(clip, time), weight)


## Puts the difference between a clip's moment and its start on top.
func top(clip: ClipLibrary.Clip, time: float, bones: PackedInt32Array, weight: float) -> void:
	_seek(clip, time)
	for i: int in bones:
		var start := clip.turns[i]
		var now := clip.turns[_a + i].slerp(clip.turns[_b + i], _share)
		turns[i] = turns[i] * Quaternion.IDENTITY.slerp(start.inverse() * now, weight)


## Rotation of one bone in a clip.
func turn_in(clip: ClipLibrary.Clip, time: float, bone: int) -> Quaternion:
	_seek(clip, time)
	return clip.turns[_a + bone].slerp(clip.turns[_b + bone], _share)


func settled(bone: int) -> Quaternion:
	return turns[bone].normalized()


## Finds the two frames around a moment; returns the hip offset there.
func _seek(clip: ClipLibrary.Clip, time: float) -> Vector3:
	var at := time / clip.length * clip.steps
	at = fposmod(at, clip.steps) if clip.loop else clampf(at, 0.0, clip.steps)
	var frame := mini(int(at), clip.steps - 1)
	_share = at - frame
	_a = frame * _bones
	_b = _a + _bones
	if _share < 0.02:
		_share = 0.0
	elif _share > 0.98:
		_share = 0.0
		_a = _b
	return clip.root[_a / _bones].lerp(clip.root[_b / _bones], _share)
