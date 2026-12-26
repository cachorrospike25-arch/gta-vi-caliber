class_name PlayerGroundState
extends PlayerState
## Feet on something: walk, jog, sprint, crouch, strafe while aiming.

## Ticks without floor contact that still count as walking (kerb lips).
const FLOOR_GRACE: float = 0.1
const AIM_TURN: float = 16.0

var crouching: bool = false
var sprinting: bool = false

var _airborne: float = 0.0
## Low only because something is overhead: gets up by itself when it can.
var _forced_low: bool = false
var _slow_left: float = 0.0
var _ladder_check: int = 0


func enter(previous: StringName, args: Dictionary) -> void:
	_airborne = 0.0
	_slow_left = args.get("slow", 0.0)
	sprinting = false
	if previous not in [&"ledge", &"ground"]:
		crouching = false
	crouching = args.get("crouch", crouching) and not _forced_low
	_forced_low = false
	if not crouching and not player.body.fits(player.global_position, PlayerTuning.STAND_HEIGHT):
		crouching = true
		_forced_low = true
	_apply_height()


func exit(_next: StringName) -> void:
	sprinting = false


func tick(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	if player.water_depth > PlayerTuning.SWIM_ENTER_DEPTH:
		player.change_state(&"swim")
		return
	_update_crouch()
	if _try_jump() or _try_ladder():
		return
	var direction := PlayerMotion.direction_from_input(player.input.move, player.camera.yaw)
	var speed := _target_speed(delta)
	if player.equipment.wants_strafe():
		_strafe(direction, speed, delta)
	else:
		_run(direction, speed, delta)
	if player.is_on_floor():
		player.velocity.y = 0.0
	else:
		player.velocity.y -= PlayerTuning.FALL_GRAVITY * delta
	if player.body.move_ground(delta):
		_airborne = 0.0
		return
	_airborne += delta
	if PlayerSlideState.is_steep(player):
		player.change_state(&"slide")
	elif _airborne > FLOOR_GRACE or player.velocity.y < -3.5:
		player.change_state(&"air", {"walked_off": true})


func _run(direction: Vector3, speed: float, delta: float) -> void:
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	var top := PlayerTuning.SPRINT_SPEED
	var push := PlayerMotion.push_off(flat, PlayerTuning.ACCEL_SLOW, PlayerTuning.ACCEL_FAST, top)
	var turn := PlayerMotion.turn_rate(flat, PlayerTuning.TURN_SLOW, PlayerTuning.TURN_FAST, top)
	player.velocity = PlayerMotion.steered(
		player.velocity,
		direction,
		speed,
		Vector2(push, PlayerTuning.DECELERATION),
		turn,
		PlayerTuning.PIVOT_ANGLE,
		delta
	)
	if direction.is_zero_approx():
		return
	flat = Vector2(player.velocity.x, player.velocity.z).length()
	var heading := player.velocity if flat > 0.6 else direction
	player.turn_toward(PlayerMotion.yaw_of(heading), PlayerTuning.TURN_SLOW, delta)


## Aiming keeps the body square to the camera; feet go anywhere.
func _strafe(direction: Vector3, speed: float, delta: float) -> void:
	var target := direction * speed
	var rate := PlayerTuning.ACCEL_SLOW if speed > 0.0 else PlayerTuning.DECELERATION
	player.velocity = PlayerMotion.accelerated(player.velocity, target, rate, delta)
	player.turn_toward(player.camera.yaw, AIM_TURN, delta)


func _target_speed(delta: float) -> float:
	var deflection := minf(player.input.move.length(), 1.0)
	var was_sprinting := sprinting
	sprinting = false
	if deflection < 0.05:
		return 0.0
	var speed := PlayerTuning.JOG_SPEED
	if player.equipment.wants_strafe():
		speed = minf(PlayerTuning.AIM_SPEED, PlayerTuning.CROUCH_SPEED if crouching else 99.0)
		speed *= deflection
	elif crouching:
		speed = PlayerTuning.CROUCH_SPEED * maxf(deflection, 0.4)
	elif _can_sprint(deflection, was_sprinting) and player.vitals.drain(_sprint_cost(), delta):
		sprinting = true
		speed = PlayerTuning.SPRINT_SPEED
	elif deflection < PlayerTuning.JOG_DEFLECTION:
		speed = PlayerTuning.WALK_SPEED * maxf(deflection / PlayerTuning.JOG_DEFLECTION, 0.45)
	if _slow_left > 0.0:
		speed *= 0.45
	return speed * player.speed_scale()


func _can_sprint(deflection: float, already: bool) -> bool:
	if not player.input.sprint or deflection < 0.5 or _slow_left > 0.0:
		return false
	return already or player.vitals.stamina > 4.0 or player.vitals.boost_left > 0.0


func _sprint_cost() -> float:
	return PlayerTuning.SPRINT_COST


func _update_crouch() -> void:
	if player.input.holds_crouch and not _forced_low:
		set_crouching(player.input.crouch_held)
	elif player.input.crouch_pressed:
		set_crouching(not crouching)
	elif crouching and player.input.sprint and player.input.move.length() > 0.5:
		set_crouching(false)
	elif _forced_low and Engine.get_physics_frames() % 8 == 0:
		set_crouching(false)


## Standing up needs headroom; otherwise the player stays low.
func set_crouching(wanted: bool) -> void:
	if wanted == crouching:
		return
	if not wanted:
		if not player.body.fits(player.global_position, PlayerTuning.STAND_HEIGHT):
			return
	crouching = wanted
	_forced_low = false
	_apply_height()


func _apply_height() -> void:
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT if crouching else PlayerTuning.STAND_HEIGHT)


func _try_jump() -> bool:
	if not player.jump_clock.is_ready():
		return false
	player.jump_clock.spend()
	var direction := PlayerMotion.direction_from_input(player.input.move, player.camera.yaw)
	if player.equipment.is_guarding() and not direction.is_zero_approx():
		if player.vitals.spend(PlayerTuning.DODGE_COST):
			player.change_state(&"dodge", {"direction": direction})
			return true
		return false
	if crouching:
		set_crouching(false)
		return false
	var ahead := direction if direction else PlayerMotion.forward_of(player.facing)
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	var reach := PlayerTuning.LEDGE_REACH + flat * 0.09
	var ledge := LedgeProbe.find(player.body, ahead, reach, PlayerTuning.MANTLE_MAX)
	if not ledge.is_empty():
		player.change_state(&"ledge", ledge)
		return true
	var fresh := player.vitals.spend(PlayerTuning.JUMP_COST)
	player.change_state(&"air", {"jump": 1.0 if fresh else 0.6})
	return true


## Ladders latch when the player walks into one, or backs onto it at the top.
func _try_ladder() -> bool:
	_ladder_check += 1
	if not player.input.wants_to_move() or _ladder_check % 3 != 0:
		return false
	var ladder := LadderProbe.find(player)
	if ladder.is_empty():
		return false
	var direction := PlayerMotion.direction_from_input(player.input.move, player.camera.yaw)
	var into := direction.dot(ladder["inward"])
	var at_top: bool = player.global_position.y > float(ladder["top"]) - 0.6
	if (at_top and into < -0.4) or (not at_top and into > 0.4):
		player.change_state(&"ladder", ladder)
		return true
	return false


func stance() -> StringName:
	return &"crouch" if crouching else &"stand"


func allows_equipment() -> bool:
	return true


func allows_interaction() -> bool:
	return true


func camera_mode() -> StringName:
	if sprinting:
		return &"sprint"
	return &"crouch" if crouching else &"normal"
