class_name PlayerSwimState
extends PlayerState
## Swimming on the surface and diving. Ravi is a rescue diver: he is good at
## this, but air still runs out.

## Beyond this the current brings the swimmer back to the island.
const SEA_EDGE: float = 3950.0
const PLUNGE_SAFE: float = 16.0
const BUBBLE_SECONDS: float = 2.4

var diving: bool = false

var _shallow: float = 0.0
var _bubbles: float = 0.0
var _warned: bool = false


func enter(_previous: StringName, args: Dictionary) -> void:
	diving = false
	_shallow = 0.0
	_warned = false
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT)
	player.equipment.holster()
	var plunge: float = args.get("plunge", 0.0)
	if plunge > 1.0:
		CombatFx.splash(_surface_point(), minf(plunge * 0.2, 2.0))
		var id := &"splash_big" if plunge > 4.0 else &"splash_small"
		Sound.play_at(id, _surface_point(), clampf(plunge - 10.0, -8.0, 4.0))
		player.velocity *= Vector3(0.6, 0.45, 0.6)
	if plunge > PLUNGE_SAFE:
		player.apply_damage((plunge - PLUNGE_SAFE) * 3.0, {"kind": &"fall"})


func exit(_next: StringName) -> void:
	diving = false


func tick(delta: float) -> void:
	var depth := player.water_depth
	if _leave(depth, delta):
		return
	var input := player.input
	_update_diving(input, depth)
	var direction := _swim_direction(input)
	var speed := PlayerTuning.SWIM_SPEED
	if input.sprint and not direction.is_zero_approx():
		if player.vitals.drain(PlayerTuning.SPRINT_COST * 1.2, delta):
			speed = PlayerTuning.SWIM_SPRINT
	if diving:
		_dive(direction, speed, delta)
	else:
		_float(direction, speed, depth, delta)
	_pull_back(delta)
	if direction.length_squared() > 0.05 and Vector2(direction.x, direction.z).length() > 0.1:
		player.turn_toward(PlayerMotion.yaw_of(direction), 5.0, delta)
	player.body.move_free()
	_breathe_out(delta)


## Wading out, or pulling up onto a pier or boat with jump.
func _leave(depth: float, delta: float) -> bool:
	if depth < PlayerTuning.SWIM_EXIT_DEPTH and player.is_on_floor():
		_shallow += delta
		if _shallow > 0.1:
			player.change_state(&"ground")
			return true
	else:
		_shallow = 0.0
	if depth < 0.4 and not player.is_on_floor():
		player.change_state(&"air")
		return true
	if not diving and player.jump_clock.pressed_recently():
		player.jump_clock.spend()
		var ahead := PlayerMotion.forward_of(player.facing)
		var ledge := LedgeProbe.find(player.body, ahead, 0.9, PlayerTuning.MANTLE_MAX + 0.6)
		if not ledge.is_empty():
			ledge["over"] = false
			player.change_state(&"ledge", ledge)
			return true
	return false


func _update_diving(input: PlayerInput, depth: float) -> void:
	if not diving:
		if input.crouch_held and depth > PlayerTuning.FLOAT_DEPTH - 0.3:
			diving = true
			player.velocity.y = -1.4
			Sound.play_at(&"dive", _surface_point(), -4.0)
	elif depth < PlayerTuning.FLOAT_DEPTH + 0.05 and player.velocity.y > -0.1:
		diving = input.crouch_held


## Underwater the camera steers in three dimensions; on the surface only yaw.
func _swim_direction(input: PlayerInput) -> Vector3:
	if not diving:
		return PlayerMotion.direction_from_input(input.move, player.camera.yaw)
	var view := player.camera.view_basis()
	var direction := view * Vector3(input.move.x, 0.0, input.move.y)
	if input.jump_held:
		direction.y += 1.0
	if input.crouch_held:
		direction.y -= 1.0
	return direction.limit_length(1.0)


func _dive(direction: Vector3, speed: float, delta: float) -> void:
	var target := direction * maxf(speed, PlayerTuning.DIVE_SPEED)
	if direction.is_zero_approx():
		target.y = 0.12
	player.velocity = player.velocity.move_toward(target, PlayerTuning.SWIM_ACCEL * delta)


func _float(direction: Vector3, speed: float, depth: float, delta: float) -> void:
	var flat := PlayerMotion.accelerated(
		player.velocity, direction * speed, PlayerTuning.SWIM_ACCEL, delta
	)
	var offset := depth - PlayerTuning.FLOAT_DEPTH
	flat.y = PlayerMotion.float_speed(offset, player.velocity.y, delta)
	player.velocity = flat


func _pull_back(delta: float) -> void:
	var out := maxf(absf(player.global_position.x), absf(player.global_position.z)) - SEA_EDGE
	if out < 0.0:
		return
	var home := -Vector3(player.global_position.x, 0.0, player.global_position.z).normalized()
	player.velocity += home * (6.0 + out * 0.1) * delta
	if not _warned:
		_warned = true
		Events.notify.emit("A corrente puxa você de volta para a ilha.", &"warning")


func _breathe_out(delta: float) -> void:
	if not is_submerged():
		return
	_bubbles -= delta
	if _bubbles <= 0.0:
		_bubbles = BUBBLE_SECONDS
		CombatFx.bubbles(player.eye_position())


func is_submerged() -> bool:
	return diving and player.water_depth > PlayerTuning.FLOAT_DEPTH + 0.15


func _surface_point() -> Vector3:
	var at := player.global_position
	return Vector3(at.x, at.y + maxf(player.water_depth, 0.0), at.z)


func rig_speed() -> float:
	return player.velocity.length()


func stance() -> StringName:
	return &"swim"


func camera_mode() -> StringName:
	return &"dive" if diving else &"swim"
