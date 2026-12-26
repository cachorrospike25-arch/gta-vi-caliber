extends RefCounted
## Damage, cones, guard, swings, thrown arcs, the strike chain, aim help.


func test_damage_falls_with_distance_to_a_floor() -> bool:
	var data := {"falloff": Vector2(20.0, 60.0), "least": 0.4}
	var close := WeaponMath.damage_at(data, 30.0, 10.0)
	var middle := WeaponMath.damage_at(data, 30.0, 40.0)
	var far := WeaponMath.damage_at(data, 30.0, 500.0)
	return (
		is_equal_approx(close, 30.0)
		and middle < 30.0
		and middle > 12.0
		and is_equal_approx(far, 12.0)
	)


func test_shots_stay_inside_the_cone() -> bool:
	var random := RandomNumberGenerator.new()
	random.seed = 9
	var ahead := Vector3(0.3, -0.2, -1.0).normalized()
	for _i in 300:
		var shot := WeaponMath.in_cone(ahead, 4.0, random.randf(), random.randf())
		if rad_to_deg(shot.angle_to(ahead)) > 4.01 or not shot.is_normalized():
			return false
	return WeaponMath.in_cone(ahead, 0.0, 0.5, 0.5).is_equal_approx(ahead)


func test_crouching_steadies_and_running_does_not() -> bool:
	var still := WeaponMath.cone(1.0, 0.0, 0.0, false, false)
	var low := WeaponMath.cone(1.0, 0.0, 0.0, true, false)
	var running := WeaponMath.cone(1.0, 0.0, 7.0, false, false)
	var jumping := WeaponMath.cone(1.0, 0.0, 7.0, false, true)
	return low < still and still < running and running < jumping


func test_bloom_grows_to_a_limit_and_settles() -> bool:
	var bloom := 0.0
	for _i in 20:
		bloom = WeaponMath.bloom_after_shot(bloom, 0.75, 3.6)
	var full := is_equal_approx(bloom, 3.6)
	for _i in 60:
		bloom = WeaponMath.bloom_recovered(bloom, 1.0 / 60.0)
	return full and bloom == 0.0


func test_a_guard_covers_the_front_only() -> bool:
	return (
		WeaponMath.is_guarded(Vector3.FORWARD, Vector3.BACK)
		and not WeaponMath.is_guarded(Vector3.FORWARD, Vector3.FORWARD)
		and not WeaponMath.is_guarded(Vector3.FORWARD, Vector3.RIGHT)
	)


func test_a_swing_reaches_what_is_in_front() -> bool:
	return (
		WeaponMath.in_swing(Vector3.FORWARD, Vector3(0.2, 0.0, -1.5), 1.4, 90.0, 0.35)
		and not WeaponMath.in_swing(Vector3.FORWARD, Vector3(0.0, 0.0, 1.5), 1.4, 90.0, 0.35)
		and not WeaponMath.in_swing(Vector3.FORWARD, Vector3(0.0, 0.0, -3.0), 1.4, 90.0, 0.35)
		and not WeaponMath.in_swing(Vector3.FORWARD, Vector3(0.0, 2.4, -1.0), 1.4, 90.0, 0.35)
	)


func test_a_throw_comes_down_and_the_preview_matches() -> bool:
	var launch := WeaponMath.throw_velocity(Vector3.FORWARD, 14.0)
	var points := WeaponMath.arc_points(Vector3.UP, launch, 0.1, 20)
	var end := WeaponMath.arc_position(Vector3.UP, launch, 1.9)
	return points[19].is_equal_approx(end) and points[3].y > 1.0 and end.y < 0.0


func test_bouncing_loses_speed_and_turns_away() -> bool:
	var after := WeaponMath.bounced(Vector3(3.0, -6.0, 0.0), Vector3.UP, 0.4)
	return after.y > 0.0 and after.length() < Vector3(3.0, -6.0, 0.0).length() * 0.8


func test_tapping_chains_three_strikes() -> bool:
	var combo := MeleeCombo.new()
	var steps: Array[int] = []
	for _i in 4:
		combo.tick(0.1, true, true)
		var strike := combo.tick(0.05, false, false)
		if strike != &"light":
			return false
		combo.begin(strike, 0.3)
		steps.append(combo.step)
		combo.tick(0.35, false, false)
	return steps == ([0, 1, 2, 0] as Array[int])


func test_holding_makes_a_heavy_strike() -> bool:
	var combo := MeleeCombo.new()
	combo.tick(0.05, true, true)
	var early := combo.tick(0.1, false, true)
	var late := combo.tick(0.3, false, true)
	return early == &"" and late == &"heavy"


func test_a_pause_restarts_the_chain() -> bool:
	var combo := MeleeCombo.new()
	combo.begin(&"light", 0.3)
	combo.tick(0.35, false, false)
	combo.tick(1.0, false, false)
	combo.begin(&"light", 0.3)
	return combo.step == 0


func test_the_stick_slows_down_near_the_target_only() -> bool:
	var on_it := AimAssist.friction_at(0.5, 1.6, 6.0, 0.42)
	var beside := AimAssist.friction_at(4.0, 1.6, 6.0, 0.42)
	var away := AimAssist.friction_at(12.0, 1.6, 6.0, 0.42)
	return is_equal_approx(on_it, 0.42) and beside > on_it and beside < 1.0 and away == 1.0


func test_equipment_is_balanced() -> bool:
	# No launcher may empty a health bar in under a quarter of a second, and
	# each needs under two and a half seconds of steady fire up close.
	for item in ItemDb.of_category(&"equipment"):
		var kind: StringName = item.data.get("class", &"")
		if kind not in [&"shot", &"scatter", &"auto"]:
			continue
		var per_shot: float = item.data["damage"] * item.data.get("pellets", 1)
		var seconds := (ceilf(100.0 / per_shot) - 1.0) / float(item.data["rate"])
		if seconds < 0.25 or seconds > 2.5:
			print("    %s takes %.2f s" % [item.id, seconds])
			return false
	return true


func _shots_in(marksman: Marksman, seconds: float) -> int:
	var shots := 0
	for _i in ceili(seconds * 60.0):
		if marksman.tick(1.0 / 60.0, true, true):
			shots += 1
	return shots


func test_people_need_time_to_react() -> bool:
	var slow := Marksman.new(0.0, {"class": &"shot", "rate": 5.0}, 3)
	var quick := Marksman.new(1.0, {"class": &"shot", "rate": 5.0}, 3)
	return _shots_in(slow, 0.9) == 0 and _shots_in(quick, 0.6) > 0


func test_people_fire_in_bursts_not_at_machine_speed() -> bool:
	var marksman := Marksman.new(0.5, {"class": &"auto", "rate": 11.0}, 3)
	var shots := _shots_in(marksman, 20.0)
	return shots > 30 and shots < 110


func test_aim_settles_and_skill_tightens_it() -> bool:
	var marksman := Marksman.new(0.5, {"rate": 4.0}, 3)
	var first := marksman.error(0.0, false)
	_shots_in(marksman, 3.0)
	var settled := marksman.error(0.0, false)
	var running := marksman.error(7.0, false)
	marksman.rattle()
	var hurt := marksman.error(0.0, false)
	var expert := Marksman.new(1.0, {"rate": 4.0}, 3).error(0.0, false)
	return first > settled * 2.0 and running > settled and hurt > settled and expert < first
