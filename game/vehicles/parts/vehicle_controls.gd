class_name VehicleControls
extends RefCounted
## Turns raw input (player or AI) into smooth pedals and steering.

const STEER_RISE: float = 3.4
const STEER_RETURN: float = 5.5
const PEDAL_RATE: float = 5.0
## Below this speed (m/s) the brake pedal turns into reverse.
const TURNAROUND: float = 0.9
## Sideways angle (radians) of normal cornering, which needs no correction.
const CALM_SLIP: float = 0.09

var throttle: float = 0.0
var brake: float = 0.0
var hand: float = 0.0
## Steering angle in radians, + left.
var steer: float = 0.0
## -1..1 position of the steering wheel.
var wheel: float = 0.0
## Driver wants to go backwards.
var reversing: bool = false


## Player pedals: x throttle 0..1, y brake 0..1, z steering -1..1 (+ left),
## w handbrake. The walking keys work too, but not the left stick: pushing it
## forward while steering must not press a pedal.
static func from_player() -> Vector4:
	var turn := Input.get_axis("move_right", "move_left")
	turn = signf(turn) * pow(absf(turn), 1.35)
	var go := Input.get_action_strength("throttle")
	var stop := Input.get_action_strength("brake")
	if absf(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)) < 0.15:
		go = maxf(go, Input.get_action_strength("move_forward"))
		stop = maxf(stop, Input.get_action_strength("move_back"))
	var hand := maxf(Input.get_action_strength("handbrake"), Input.get_action_strength("jump"))
	return Vector4(go, stop, turn, hand)


## AI pedals use a signed throttle: negative means reverse, and the brake
## never does.
func update_ai(
	delta: float, order: Vector4, speed: float, steer_limit: float, side_slip: float
) -> void:
	reversing = order.x < -0.02
	var backwards := maxf(-order.x, 0.0)
	var raw := Vector4(maxf(order.x, 0.0), maxf(order.z, backwards), order.y, order.w)
	if reversing:
		raw.x = order.z
	_work(delta, raw, speed, steer_limit, side_slip, 0.35)


## raw: see from_player(). speed: along the vehicle, + forward.
func update(
	delta: float, raw: Vector4, speed: float, steer_limit: float, side_slip: float, assist: float
) -> void:
	_choose_direction(raw, speed)
	_work(delta, raw, speed, steer_limit, side_slip, assist)


func _work(
	delta: float, raw: Vector4, speed: float, steer_limit: float, side_slip: float, assist: float
) -> void:
	var go := raw.y if reversing else raw.x
	var stop := raw.x if reversing else raw.y
	if reversing and speed > TURNAROUND or not reversing and speed < -TURNAROUND:
		stop = maxf(stop, go)
		go = 0.0
	throttle = move_toward(throttle, go, PEDAL_RATE * 1.6 * delta)
	brake = move_toward(brake, stop, PEDAL_RATE * 1.4 * delta)
	hand = move_toward(hand, raw.w, 9.0 * delta)
	var quick := absf(speed) * 0.018
	var rate := STEER_RISE - minf(quick, 1.1)
	if absf(raw.z) < absf(wheel) or raw.z * wheel < 0.0:
		rate = STEER_RETURN
	wheel = move_toward(wheel, clampf(raw.z, -1.0, 1.0), rate * delta)
	steer = wheel * steer_limit
	if speed > 6.0:
		# Turns the wheels a little into a slide, as a driver would.
		var beyond := maxf(absf(side_slip) - CALM_SLIP, 0.0)
		steer -= signf(side_slip) * minf(beyond, 0.6) * assist


func _choose_direction(raw: Vector4, speed: float) -> void:
	if not reversing and raw.y > 0.1 and raw.x < 0.1 and speed < TURNAROUND and raw.w < 0.5:
		reversing = brake < 0.3 or speed < 0.25
	elif reversing and raw.x > 0.1 and speed > -TURNAROUND:
		reversing = false


func clear() -> void:
	throttle = 0.0
	brake = 0.0
	hand = 0.0
	wheel = 0.0
	steer = 0.0
	reversing = false
