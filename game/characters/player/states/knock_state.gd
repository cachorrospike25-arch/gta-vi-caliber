class_name PlayerKnockState
extends PlayerState
## Thrown off balance: a short stagger on the feet, or a full tumble with a
## flight, a slide and getting up again. args: velocity, light (bool).

const STAGGER_SECONDS: float = 0.55
const LIE_SECONDS: float = 0.4
const RISE_SECONDS: float = 1.0
const SLIDE_FRICTION: float = 9.5

var _light: bool = false
var _phase: StringName = &"fly"
var _time: float = 0.0
var _peak: float = 0.0


func enter(_previous: StringName, args: Dictionary) -> void:
	_light = args.get("light", false)
	_phase = &"fly"
	_time = 0.0
	_peak = player.global_position.y
	player.velocity = args.get("velocity", player.velocity)
	player.equipment.interrupt()
	if _light:
		player.visual.play(&"stumble")
		return
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT)
	player.visual.play(&"fall")
	Sound.play_at(&"body_fall", player.global_position, -4.0)


func tick(delta: float) -> void:
	_time += delta
	if player.is_on_floor():
		var friction := SLIDE_FRICTION * (1.8 if _light else 1.0)
		var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
		flat = flat.move_toward(Vector3.ZERO, friction * delta)
		player.velocity = Vector3(flat.x, minf(player.velocity.y, 0.0), flat.z)
	else:
		player.velocity.y -= PlayerTuning.FALL_GRAVITY * 0.8 * delta
	var falling := not player.is_on_floor()
	player.body.move_free()
	_peak = maxf(_peak, player.global_position.y)
	if player.water_depth > PlayerTuning.SWIM_ENTER_DEPTH:
		player.change_state(&"swim", {"plunge": _peak - player.global_position.y})
		return
	if falling and player.is_on_floor():
		_hit_ground()
	match _phase:
		&"fly":
			_tick_fly()
		&"lie":
			if _time > LIE_SECONDS and player.health > 0.0:
				_phase = &"rise"
				_time = 0.0
				player.visual.play(&"get_up")
		&"rise":
			if _time > RISE_SECONDS:
				player.change_state(&"ground")


func _tick_fly() -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if _light:
		if _time > STAGGER_SECONDS and player.is_on_floor():
			player.change_state(&"ground", {"slow": 0.15})
		elif _time > 1.5:
			player.change_state(&"air")
	elif player.is_on_floor() and _time > 0.45 and speed < 0.9:
		_phase = &"lie"
		_time = 0.0


func _hit_ground() -> void:
	var drop := _peak - player.global_position.y
	_peak = player.global_position.y
	var damage := PlayerMotion.fall_damage(
		drop, PlayerTuning.SAFE_FALL, PlayerTuning.LETHAL_FALL
	)
	CombatFx.dust(player.global_position, 1.0)
	if damage > 0.0:
		player.apply_damage(damage, {"kind": &"fall"})


func rig_speed() -> float:
	return 0.0


func stance() -> StringName:
	return &"stand" if _light or _phase == &"rise" else &"air"


func camera_mode() -> StringName:
	return &"normal" if _light else &"downed"
