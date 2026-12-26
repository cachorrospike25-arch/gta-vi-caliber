class_name PlayerGlideState
extends PlayerState
## Under the parachute: forward speed trades against sink rate, turning banks
## the canopy, and pulling back just before landing flares.

const SINK: float = 3.4
const FAST_SINK: float = 7.5
const FLARE_SINK: float = 1.9
const FORWARD: float = 8.5
const FAST_FORWARD: float = 14.0
const FLARE_FORWARD: float = 4.5
const TURN: float = 1.15
const RESPONSE: float = 9.0
const CATCH: float = 1.8

var _heading: float = 0.0
var _bank: float = 0.0
var _canopy: ParachuteCanopy = null


func enter(_previous: StringName, _args: Dictionary) -> void:
	_heading = player.facing
	_bank = 0.0
	player.body.set_height(PlayerTuning.STAND_HEIGHT)
	player.equipment.holster()
	_canopy = ParachuteCanopy.new()
	player.visual.add_child(_canopy)
	player.camera.shake(0.35)
	Sound.play_at(&"cloth", player.global_position, 4.0)
	Game.add_stat(&"parachute_jumps")


func exit(_next: StringName) -> void:
	if is_instance_valid(_canopy):
		_canopy.release()
	_canopy = null


func tick(delta: float) -> void:
	var input := player.input
	if input.jump_pressed and player.body.height_above_ground() > 2.0:
		player.jump_clock.spend()
		player.change_state(&"air")
		return
	_bank = move_toward(_bank, input.move.x, 1.8 * delta)
	_heading = wrapf(_heading - _bank * TURN * delta, -PI, PI)
	var dive := clampf(-input.move.y, 0.0, 1.0)
	var flare := clampf(input.move.y, 0.0, 1.0)
	var sink := lerpf(lerpf(SINK, FAST_SINK, dive), FLARE_SINK, flare)
	var forward := lerpf(lerpf(FORWARD, FAST_FORWARD, dive), FLARE_FORWARD, flare)
	var target := PlayerMotion.forward_of(_heading) * forward + Vector3.DOWN * sink
	target += Vector3(Weather.wind.x, 0.0, Weather.wind.z) * 0.4
	# The faster the fall, the harder the canopy catches it.
	var catching := RESPONSE + maxf(-player.velocity.y - sink, 0.0) * CATCH
	player.velocity = player.velocity.move_toward(target, catching * delta)
	player.turn_toward(_heading, 6.0, delta)
	if is_instance_valid(_canopy):
		_canopy.pose(_bank, dive - flare)
	player.body.move_free()
	if player.water_depth > PlayerTuning.SWIM_ENTER_DEPTH - 0.4:
		player.change_state(&"swim", {"plunge": 1.5})
	elif player.is_on_floor():
		_touch_down()


func _touch_down() -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed > FORWARD + 1.5:
		player.apply_damage((speed - FORWARD) * 2.0, {"kind": &"fall"})
		if player.health > 0.0:
			player.change_state(&"knock", {"velocity": player.velocity})
		return
	player.visual.play(&"land")
	player.change_state(&"ground", {"slow": 0.35})


func rig_speed() -> float:
	return 0.0


func stance() -> StringName:
	return &"air"


func camera_mode() -> StringName:
	return &"glide"
