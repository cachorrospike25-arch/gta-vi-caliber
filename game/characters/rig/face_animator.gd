class_name FaceAnimator
extends RefCounted
## Expressions, blinking, small eye movements and lip flapping of one head.

const EXPRESSIONS: Dictionary = {
	&"neutral": {},
	&"happy": {&"smile": 0.85, &"squint": 0.25},
	&"angry": {&"angry": 0.9, &"squint": 0.3},
	&"scared": {&"fear": 0.9, &"brow_up": 0.3},
	&"sad": {&"sad": 0.9},
	&"surprised": {&"surprise": 0.9, &"brow_up": 0.4},
	&"pain": {&"pain": 0.95},
}
const VISEMES: Array[StringName] = [&"open", &"ee", &"oo", &"mbp"]
const FAST := 14.0

var random := RandomNumberGenerator.new()
var talking := false
var gaze := Vector2.ZERO

var _heads: Array[MeshInstance3D] = []
var _targets: Dictionary = {}
var _values: Dictionary = {}
var _rest: Dictionary = {}
var _blink_in := 2.0
var _blink := 0.0
var _syllable_in := 0.0
var _dart_in := 1.0
var _dart := Vector2.ZERO


## Heads and beards that share the same weights.
func bind(heads: Array[MeshInstance3D], rest: Dictionary) -> void:
	_heads = heads
	_rest = rest
	for shape: StringName in _values:
		_write(shape, _values[shape])


func set_expression(expression: StringName, weight: float = 1.0) -> void:
	for shape: StringName in _targets:
		if not shape in VISEMES:
			_targets[shape] = 0.0
	var wanted: Dictionary = EXPRESSIONS.get(expression, {})
	for shape: StringName in wanted:
		_targets[shape] = wanted[shape] * weight


func process(delta: float) -> void:
	_talk(delta)
	for shape: StringName in _targets:
		var now: float = _values.get(shape, 0.0)
		var target: float = _targets[shape]
		if absf(now - target) < 0.002:
			continue
		var speed := FAST * 1.4 if shape in VISEMES else FAST * 0.45
		now = lerpf(now, target, 1.0 - exp(-speed * delta))
		_values[shape] = now
		_write(shape, now)
	_blink_eyes(delta)
	_move_eyes(delta)


func _talk(delta: float) -> void:
	if not talking:
		for shape in VISEMES:
			if _targets.get(shape, 0.0) != 0.0:
				_targets[shape] = 0.0
		return
	_syllable_in -= delta
	if _syllable_in > 0.0:
		return
	for shape in VISEMES:
		_targets[shape] = 0.0
	if random.randf() < 0.16:
		# Short pause between words.
		_syllable_in = random.randf_range(0.10, 0.28)
		return
	_syllable_in = random.randf_range(0.07, 0.15)
	var kind := random.randf()
	if kind < 0.18:
		_targets[&"mbp"] = random.randf_range(0.5, 0.9)
	elif kind < 0.42:
		_targets[&"ee"] = random.randf_range(0.3, 0.7)
		_targets[&"open"] = random.randf_range(0.08, 0.25)
	elif kind < 0.62:
		_targets[&"oo"] = random.randf_range(0.4, 0.8)
		_targets[&"open"] = random.randf_range(0.05, 0.25)
	else:
		_targets[&"open"] = random.randf_range(0.25, 0.65)


func _blink_eyes(delta: float) -> void:
	_blink_in -= delta
	if _blink_in > 0.0:
		return
	_blink += delta
	var closed := sin(clampf(_blink / 0.17, 0.0, 1.0) * PI)
	_write(&"blink", closed)
	if _blink >= 0.17:
		_blink = 0.0
		_blink_in = 0.12 if random.randf() < 0.12 else random.randf_range(1.8, 6.0)
		_write(&"blink", 0.0)


func _move_eyes(delta: float) -> void:
	_dart_in -= delta
	if _dart_in <= 0.0:
		_dart_in = random.randf_range(0.5, 2.6)
		_dart = Vector2(random.randfn(0.0, 0.07), random.randfn(0.0, 0.035))
		if not _heads.is_empty() and is_instance_valid(_heads[0]):
			var look := (gaze + _dart).clamp(Vector2(-0.34, -0.2), Vector2(0.34, 0.2))
			_heads[0].set_instance_shader_parameter(&"gaze", Vector4(look.x, look.y, 0.4, 0.2))


func _write(shape: StringName, value: float) -> void:
	for head in _heads:
		if not is_instance_valid(head) or head.mesh == null:
			continue
		var index: int = CharacterParts.shape_index(head.mesh).get(shape, -1)
		if index >= 0:
			head.set_blend_shape_value(index, value + _rest.get(shape, 0.0))
