extends RefCounted
## Turning, jumping, falling, climbing, floating and getting hit.

const TICK: float = 1.0 / 60.0


func _run_steered(from: Vector3, direction: Vector3, speed: float, ticks: int) -> Vector3:
	var velocity := from
	for _i in ticks:
		velocity = PlayerMotion.steered(
			velocity, direction, speed, Vector2(22.0, 23.0), 11.0, deg_to_rad(115.0), TICK
		)
	return velocity


func test_steering_reaches_speed_and_keeps_vertical() -> bool:
	var velocity := _run_steered(Vector3(0.0, -3.0, 0.0), Vector3.FORWARD, 4.4, 60)
	return velocity.is_equal_approx(Vector3(0.0, -3.0, -4.4))


func test_reversing_brakes_before_it_pushes_off() -> bool:
	var first := _run_steered(Vector3(0.0, 0.0, -4.4), Vector3.BACK, 4.4, 5)
	var later := _run_steered(Vector3(0.0, 0.0, -4.4), Vector3.BACK, 4.4, 60)
	return first.z < 0.0 and first.z > -4.4 and is_equal_approx(later.z, 4.4)


func test_turning_never_slides_sideways() -> bool:
	# A quarter turn bends the path; the speed stays along the heading.
	var velocity := _run_steered(Vector3(0.0, 0.0, -4.4), Vector3.RIGHT, 4.4, 4)
	return velocity.x > 0.0 and velocity.z < 0.0 and velocity.length() <= 4.41


func test_jump_speed_reaches_the_height() -> bool:
	var speed := PlayerMotion.jump_speed(1.08, 13.5)
	return is_equal_approx(speed * speed / (2.0 * 13.5), 1.08)


func test_gravity_is_lightest_while_holding_jump() -> bool:
	var held := PlayerMotion.air_gravity(3.0, true, 13.5, 19.0, 26.0)
	var cut := PlayerMotion.air_gravity(3.0, false, 13.5, 19.0, 26.0)
	var falling := PlayerMotion.air_gravity(-1.0, true, 13.5, 19.0, 26.0)
	return held == 13.5 and cut == 26.0 and falling == 19.0


func test_short_falls_are_free_and_long_ones_deadly() -> bool:
	var safe := PlayerMotion.fall_damage(4.0, 4.2, 17.0)
	var middle := PlayerMotion.fall_damage(9.0, 4.2, 17.0)
	var lethal := PlayerMotion.fall_damage(17.0, 4.2, 17.0)
	return safe == 0.0 and middle > 10.0 and middle < 60.0 and is_equal_approx(lethal, 100.0)


func test_ledge_path_rises_before_it_crosses() -> bool:
	var from := Vector3.ZERO
	var to := Vector3(0.0, 1.9, -1.0)
	var third := PlayerMotion.ledge_path(from, to, to, 0.35)
	return (
		PlayerMotion.ledge_path(from, to, to, 0.0).is_equal_approx(from)
		and PlayerMotion.ledge_path(from, to, to, 1.0).is_equal_approx(to)
		and third.y > 0.5
		and is_zero_approx(third.z)
	)


func test_a_floating_body_settles() -> bool:
	var offset := 1.0
	var speed := 0.0
	for _i in 300:
		speed = PlayerMotion.float_speed(offset, speed, TICK)
		offset -= speed * TICK
	return absf(offset) < 0.02 and absf(speed) < 0.05


func test_a_slow_bump_does_no_damage() -> bool:
	return (
		PlayerMotion.impact_damage(3.0, 3.6, 3.3) == 0.0
		and is_equal_approx(PlayerMotion.impact_damage(13.6, 3.6, 3.3), 33.0)
	)


func test_a_hit_throws_along_and_up_within_limits() -> bool:
	var push := PlayerMotion.knock_velocity(Vector3(0.0, 0.0, -12.0), Vector3.RIGHT)
	var wild := PlayerMotion.knock_velocity(Vector3(0.0, 0.0, -90.0), Vector3.RIGHT)
	return push.z < -8.0 and push.x > 0.0 and push.y > 1.0 and wild.length() <= 22.01


func test_sliding_goes_downhill() -> bool:
	var normal := Vector3(0.0, 0.5, -0.866)
	var velocity := Vector3.ZERO
	for _i in 30:
		velocity = PlayerMotion.slide_velocity(velocity, normal, Vector3.ZERO, 12.0, 9.0, TICK)
	return velocity.y < -1.0 and velocity.z < 0.0 and absf(velocity.dot(normal)) < 0.01


func test_screen_angle_is_clockwise_from_the_view() -> bool:
	var right := PlayerMotion.screen_angle(0.0, Vector3.RIGHT)
	var behind := PlayerMotion.screen_angle(0.0, Vector3.BACK)
	return is_equal_approx(right, PI * 0.5) and is_equal_approx(absf(behind), PI)
