class_name GaitBlend
extends RefCounted
## Which cyclic clips show a movement over the ground and how fast their
## cycle has to run so that the planted foot stays where it is. All clips
## share one phase. Pure arithmetic, no nodes.

const GAITS: Array[StringName] = [
	&"walk_slow", &"walk", &"walk_brisk", &"jog", &"run", &"sprint"
]
## Speed in m/s at which each gait looks right on a body of normal size.
const SPEEDS: Array[float] = [0.85, 1.4, 2.0, 3.2, 5.2, 7.6]
## Below this speed the steps get smaller instead of slower.
const FULL_STEP := 0.6
## Yaw rate (rad/s) at which stepping round on the spot is fully shown.
const FULL_TURN := 1.1

## The first `count` entries are in use; their weights add up to 1.
var names: Array[StringName] = [&"", &"", &"", &""]
var weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var count := 0
## Share of the cycle against standing still, 0..1.
var moving := 0.0
## Cycles per second.
var cadence := 0.0

var _strides: Dictionary


func _init(strides: Dictionary) -> void:
	_strides = strides


## Movement in the body's own frame, m/s; turn in rad/s, positive = left.
func solve(ahead: float, right: float, turn: float, size: float, crouched: bool) -> void:
	count = 0
	cadence = 0.0
	var pace := sqrt(ahead * ahead + right * right) / size
	moving = clampf(pace / FULL_STEP, 0.0, 1.0)
	if moving < 0.12 and absf(turn) > 0.3 and not crouched:
		_turn_round(turn)
		return
	if moving < 0.02:
		moving = 0.0
		return
	var straight := _straight(ahead, pace, crouched)
	var sideways := 0.0
	if absf(right) > 0.12:
		sideways = _sideways(right, absf(ahead) / straight, crouched)
	else:
		right = 0.0
	var steps := absf(ahead) / straight
	if right != 0.0:
		steps += absf(right) / sideways
	cadence = steps / (size * moving)


## Chooses the forward or backward clips; returns metres per cycle.
func _straight(ahead: float, pace: float, crouched: bool) -> float:
	if ahead < 0.0 or crouched:
		var clip := &"walk_back" if ahead < 0.0 else &"crouch_walk"
		if ahead < 0.0 and crouched:
			clip = &"crouch_back"
		_use(clip, 1.0)
		return _strides[String(clip)]
	var next := 0
	while next < SPEEDS.size() and SPEEDS[next] < pace:
		next += 1
	if next == 0 or next == SPEEDS.size():
		var only := GAITS[mini(next, GAITS.size() - 1)]
		_use(only, 1.0)
		return _strides[String(only)]
	var share := (pace - SPEEDS[next - 1]) / (SPEEDS[next] - SPEEDS[next - 1])
	_use(GAITS[next - 1], 1.0 - share)
	_use(GAITS[next], share)
	return lerpf(_strides[String(GAITS[next - 1])], _strides[String(GAITS[next])], share)


## Mixes in the sidestep so that the blend travels in the right direction.
func _sideways(right: float, straight_steps: float, crouched: bool) -> float:
	var clip := &"strafe_right" if right > 0.0 else &"strafe_left"
	if crouched:
		clip = &"crouch_right" if right > 0.0 else &"crouch_left"
	var stride: float = _strides[String(clip)]
	var share := (absf(right) / stride) / (absf(right) / stride + straight_steps)
	for i in count:
		weights[i] *= 1.0 - share
	_use(clip, share)
	return stride


func _turn_round(turn: float) -> void:
	var clip := &"turn_left" if turn > 0.0 else &"turn_right"
	moving = clampf(absf(turn) / FULL_TURN, 0.0, 1.0)
	_use(clip, 1.0)
	cadence = rad_to_deg(absf(turn)) / (float(_strides[String(clip)]) * moving)


func _use(clip: StringName, weight: float) -> void:
	names[count] = clip
	weights[count] = weight
	count += 1
