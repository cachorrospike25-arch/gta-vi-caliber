class_name CameraFeel
extends RefCounted
## Pure camera-feel math (FOV kick, smoothing, stick response, shake).
##
## Static functions only, no scene access — same testable-core pattern as
## PlayerMotion (docs/ARCHITECTURE.md). Covered by
## tests/unit/test_camera_feel.gd and test_gameplay_camera.gd.


## How far into "sprinting" the current speed is, 0..1. Used to blend the
## FOV kick in proportionally instead of snapping on a key press.
static func sprint_blend(speed: float, walk_speed: float, sprint_speed: float) -> float:
	if sprint_speed <= walk_speed:
		return 0.0
	return clampf((speed - walk_speed) / (sprint_speed - walk_speed), 0.0, 1.0)


## Target field of view for a sprint blend amount.
static func fov_for_blend(base_fov: float, kick: float, blend: float) -> float:
	return base_fov + kick * blend


## Frame-rate-independent exponential approach: composing two half-steps
## gives exactly one full step, so feel doesn't change with FPS.
static func exp_smoothed(current: float, target: float, smoothing: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-smoothing * delta))


static func exp_smoothed_vector(
	current: Vector3, target: Vector3, smoothing: float, delta: float
) -> Vector3:
	return current.lerp(target, 1.0 - exp(-smoothing * delta))


## Stick deflection to turn rate 0..1: round dead zone (no axis snapping),
## then a power curve so small corrections stay small.
static func stick_response(stick: Vector2, dead_zone: float, power: float) -> Vector2:
	var length := stick.length()
	if length <= dead_zone:
		return Vector2.ZERO
	var share := minf((length - dead_zone) / (1.0 - dead_zone), 1.0)
	return stick / length * pow(share, power)


## Extra turn speed for a stick held at the rim: 0 at once, 1 after `ramp`.
static func turn_boost(held_seconds: float, delay: float, ramp: float) -> float:
	return clampf((held_seconds - delay) / maxf(ramp, 0.001), 0.0, 1.0)


## Shake strength follows the square of trauma: small hits barely register,
## big ones rattle.
static func shake_amount(trauma: float) -> float:
	return trauma * trauma


## Zooming must not change how far the hand has to move across the target.
static func zoom_sensitivity(fov: float, base_fov: float) -> float:
	return tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(base_fov) * 0.5)


## Vertical field of view that magnifies the picture `zoom` times.
static func fov_for_zoom(base_fov: float, zoom: float) -> float:
	var half := tan(deg_to_rad(base_fov) * 0.5) / maxf(zoom, 0.01)
	return rad_to_deg(atan(half) * 2.0)


## Radius in pixels of a cone (half-angle in degrees) on a screen.
static func cone_pixels(half_angle: float, fov: float, screen_height: float) -> float:
	return tan(deg_to_rad(half_angle)) / tan(deg_to_rad(fov) * 0.5) * screen_height * 0.5
