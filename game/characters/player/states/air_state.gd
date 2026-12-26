class_name PlayerAirState
extends PlayerState
## Jumping and falling: weighty gravity, limited steering, ledge grabs,
## opening the parachute, fall damage.

const CHUTE_HEIGHT: float = 9.0
const CHUTE_MIN_FALL: float = 5.0
const HARD_LANDING: float = 2.4

## Highest point since leaving the ground.
var peak: float = 0.0

var _launch_speed: float = 0.0
var _time: float = 0.0
var _jumped: bool = false


func enter(_previous: StringName, args: Dictionary) -> void:
	_time = 0.0
	peak = player.global_position.y
	player.body.set_height(PlayerTuning.STAND_HEIGHT)
	_jumped = args.has("jump")
	if _jumped:
		_launch(float(args["jump"]))
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	_launch_speed = maxf(flat, PlayerTuning.WALK_SPEED)


func _launch(strength: float) -> void:
	var height := PlayerTuning.JUMP_HEIGHT * strength
	player.velocity.y = PlayerMotion.jump_speed(height, PlayerTuning.RISE_GRAVITY)
	player.visual.play(&"jump")
	Game.add_stat(&"jumps")
	Sound.play_at(&"jump", player.global_position, -8.0)


func tick(delta: float) -> void:
	_time += delta
	var input := player.input
	if not _jumped and player.jump_clock.is_ready():
		player.jump_clock.spend()
		_jumped = true
		_launch(1.0 if player.vitals.spend(PlayerTuning.JUMP_COST) else 0.6)
	var gravity := PlayerMotion.air_gravity(
		player.velocity.y,
		input.jump_held or not _jumped,
		PlayerTuning.RISE_GRAVITY,
		PlayerTuning.FALL_GRAVITY,
		PlayerTuning.CUT_GRAVITY
	)
	player.velocity.y = maxf(player.velocity.y - gravity * delta, -PlayerTuning.TERMINAL_SPEED)
	var direction := PlayerMotion.direction_from_input(input.move, player.camera.yaw)
	if not direction.is_zero_approx():
		var target := direction * maxf(_launch_speed, PlayerTuning.WALK_SPEED * 1.4)
		player.velocity = PlayerMotion.accelerated(
			player.velocity, target, PlayerTuning.AIR_ACCEL, delta
		)
		player.turn_toward(PlayerMotion.yaw_of(direction), 5.0, delta)
	if _try_ledge(direction) or _try_chute():
		return
	player.body.move_free()
	peak = maxf(peak, player.global_position.y)
	if player.water_depth > 0.9:
		_splash()
	elif player.is_on_floor():
		land()
	elif PlayerSlideState.is_steep(player) and player.velocity.y < 0.5:
		player.change_state(&"slide")


## Feet touched down: dust, pain, tumble or a soft step, by drop height.
func land() -> void:
	var drop := peak - player.global_position.y
	var damage := PlayerMotion.fall_damage(
		drop, PlayerTuning.SAFE_FALL, PlayerTuning.LETHAL_FALL
	)
	if drop > 0.5:
		var hard := drop > HARD_LANDING
		Sound.play_at(&"land_hard" if hard else &"land", player.global_position, -6.0)
		CombatFx.dust(player.global_position, clampf(drop * 0.12, 0.1, 0.8))
		player.camera.shake(clampf(drop * 0.05, 0.0, 0.5))
	if damage > 0.0:
		player.apply_damage(damage, {"kind": &"fall"})
	if player.health <= 0.0:
		return
	if drop > PlayerTuning.TUMBLE_FALL:
		player.change_state(&"knock", {"velocity": player.velocity * 0.6})
		return
	if drop > 0.9:
		player.visual.play(&"land")
	player.change_state(&"ground", {"slow": 0.35 if drop > HARD_LANDING else 0.0})


func _splash() -> void:
	var drop := peak - player.global_position.y
	player.change_state(&"swim", {"plunge": drop})


## Holding toward a wall within reach of the hands pulls the body up.
func _try_ledge(direction: Vector3) -> bool:
	if direction.is_zero_approx() or player.velocity.y > 2.6 or player.velocity.y < -9.0:
		return false
	if not player.input.jump_held and _time < 0.25:
		return false
	var reach := PlayerTuning.LEDGE_REACH * 0.55
	var ledge := LedgeProbe.find(player.body, direction, reach, PlayerTuning.MANTLE_MAX - 0.2)
	if ledge.is_empty() or ledge["over"]:
		return false
	player.change_state(&"ledge", ledge)
	return true


func _try_chute() -> bool:
	if not player.input.jump_pressed or player.velocity.y > -CHUTE_MIN_FALL:
		return false
	if not Inventory.has(&"parachute") or player.body.height_above_ground() < CHUTE_HEIGHT:
		return false
	player.change_state(&"glide")
	return true


func stance() -> StringName:
	return &"air"


func camera_mode() -> StringName:
	return &"air"
