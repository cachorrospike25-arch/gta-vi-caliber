class_name ThrowBehaviour
extends HandBehaviour
## Cans and buoys: hold aim (or fire) to see the arc, let go of fire to
## throw. crouch while holding cancels.

const POINTS: int = 26
const STEP: float = 0.06

var _raise: float = 0.0
var _cooldown: float = 0.0
var _ready_to_throw: bool = false
var _arc: ThrowArc = null


func put_away() -> void:
	super()
	if is_instance_valid(_arc):
		_arc.queue_free()
	_arc = null


func interrupt() -> void:
	_ready_to_throw = false
	if is_instance_valid(_arc):
		_arc.visible = false


func tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var input := player.input
	if input.fire_pressed and _cooldown <= 0.0:
		_ready_to_throw = true
	if input.crouch_pressed and _ready_to_throw:
		_ready_to_throw = false
	var raised := _cooldown <= 0.0 and (_ready_to_throw or input.aim)
	_raise = move_toward(_raise, 1.0 if raised else 0.0, delta * 6.0)
	if raised:
		_show_arc()
	elif is_instance_valid(_arc):
		_arc.visible = false
	if _ready_to_throw and not input.fire_held:
		_ready_to_throw = false
		_throw()


func _throw() -> void:
	_cooldown = 0.75
	player.visual.play(&"throw")
	Sound.play_at(data["sound"], player.global_position)
	Payloads.launch(item, player, _hand(), _aim_direction())
	Game.add_stat(&"things_thrown")
	Inventory.remove(item.id)
	if is_instance_valid(_arc):
		_arc.visible = false


func _hand() -> Vector3:
	var side := player.camera.view_basis().x * 0.25
	return player.eye_position() + Vector3.UP * 0.1 + side


func _aim_direction() -> Vector3:
	return (player.camera.view_basis() * Vector3.FORWARD).normalized()


func _show_arc() -> void:
	if not is_instance_valid(_arc):
		_arc = ThrowArc.new()
		player.get_parent().add_child(_arc)
	_arc.visible = true
	var velocity := WeaponMath.throw_velocity(_aim_direction(), data["speed"])
	var points := WeaponMath.arc_points(_hand(), velocity, STEP, POINTS)
	_arc.draw(points, data["glow"], player)


func crosshair() -> StringName:
	return &"throw" if _raise > 0.1 else &"dot"


func wants_strafe() -> bool:
	return player.input.aim or _ready_to_throw


func aim_weight() -> float:
	return _raise * 0.6


func is_busy() -> bool:
	return _ready_to_throw
