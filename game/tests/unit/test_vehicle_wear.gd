extends RefCounted
## Where crashes land, what they break, and people being hit.

const SIZE: Vector3 = Vector3(1.8, 1.45, 4.4)


func test_a_frontal_crash_lands_on_the_nose() -> bool:
	var point := DentMath.impact_point(Vector3(0.0, 0.0, 12.0), SIZE)
	return point.z < -SIZE.z * 0.45 and absf(point.x) < 0.1 and point.y > 0.3


func test_a_hit_from_the_right_lands_on_the_right() -> bool:
	var point := DentMath.impact_point(Vector3(-6.0, 0.0, 0.0), SIZE)
	return point.x > SIZE.x * 0.45 and absf(point.z) < 0.2


func test_dents_merge_and_never_exceed_the_limit() -> bool:
	var dents: Array[Vector4] = []
	dents = DentMath.add_dent(dents, Vector3(0, 0.6, -2.0), 0.1)
	dents = DentMath.add_dent(dents, Vector3(0.1, 0.6, -2.0), 0.1)
	if dents.size() != 1 or dents[0].w <= 0.1:
		return false
	for i in 20:
		dents = DentMath.add_dent(dents, Vector3(0.8, 0.6, -2.0 + i * 0.7), 0.05 + i * 0.01)
	if dents.size() != DentMath.MAX_DENTS:
		return false
	for i in 10:
		dents = DentMath.add_dent(dents, Vector3(0, 0.6, -2.0), 0.3)
	return dents.all(func(dent: Vector4) -> bool: return dent.w <= DentMath.MAX_DEPTH + 0.001)


func test_lamps_break_at_the_corners_only() -> bool:
	return (
		DentMath.lamp_at(Vector3(-0.7, 0.6, -2.1), SIZE) == 0
		and DentMath.lamp_at(Vector3(0.7, 0.6, -2.1), SIZE) == 1
		and DentMath.lamp_at(Vector3(-0.7, 0.6, 2.1), SIZE) == 2
		and DentMath.lamp_at(Vector3(0.7, 0.6, 2.1), SIZE) == 3
		and DentMath.lamp_at(Vector3(0.9, 0.6, 0.0), SIZE) == -1
	)


func test_side_hits_loosen_the_nearest_door() -> bool:
	var front := DentMath.loosened(Vector3(-0.9, 0.7, -0.4), SIZE, 10.0)
	var rear := DentMath.loosened(Vector3(0.9, 0.7, 0.8), SIZE, 10.0)
	var soft := DentMath.loosened(Vector3(0.9, 0.7, 0.8), SIZE, 3.0)
	return front.has(&"door_fl") and rear.has(&"door_rr") and soft.is_empty()


func test_crash_cost_starts_at_the_threshold_and_grows() -> bool:
	var none := DentMath.crash_cost(2.0, 2.6)
	var bump := DentMath.crash_cost(5.0, 2.6)
	var wreck := DentMath.crash_cost(25.0, 2.6)
	return none == 0.0 and bump > 2.0 and bump < 15.0 and wreck > 70.0


func test_people_are_hit_only_in_the_way() -> bool:
	var at := Transform3D.IDENTITY
	var motion := Vector3(0.0, 0.0, -10.0)
	var ahead := VehiclePeople.strike_speed(at, motion, SIZE, Vector3(0.0, 0.0, -2.5))
	var beside := VehiclePeople.strike_speed(at, motion, SIZE, Vector3(1.6, 0.0, 0.0))
	var behind := VehiclePeople.strike_speed(at, motion, SIZE, Vector3(0.0, 0.0, 2.5))
	return ahead > 9.5 and beside == 0.0 and behind == 0.0


func test_walking_pace_does_not_hurt() -> bool:
	return VehiclePeople.damage_for(2.0) == 0.0 and VehiclePeople.damage_for(16.0) > 90.0
