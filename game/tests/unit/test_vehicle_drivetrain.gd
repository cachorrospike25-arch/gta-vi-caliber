extends RefCounted
## Gears, power and tyre rules of the vehicles (pure maths, no scene).


func _train(id: StringName) -> Drivetrain:
	return Drivetrain.for_spec(VehicleCatalog.get_spec(id))


func test_gears_rise_and_the_last_one_holds_the_top_speed() -> bool:
	var speeds := Drivetrain.spread_gears(6, 60.0)
	for i in range(1, speeds.size()):
		if speeds[i] <= speeds[i - 1]:
			return false
	return speeds.size() == 6 and speeds[5] > 60.0 and speeds[5] < 66.0


func test_engine_and_drag_balance_at_the_top_speed() -> bool:
	for spec in VehicleCatalog.all():
		if spec.category == &"boat":
			continue
		var train := Drivetrain.for_spec(spec)
		var pull := train.force_in_gear(train.gear_speeds.size(), spec.top_speed)
		var rolling := Drivetrain.ROLLING * spec.mass * Drivetrain.GRAVITY
		var drag := train.drag * spec.top_speed * spec.top_speed + rolling
		if absf(pull - drag) > pull * 0.02:
			return false
	return true


func test_sprint_matches_the_catalogue() -> bool:
	for id: StringName in [&"marujo_pipa", &"marujo_travessia", &"sargaco_restinga"]:
		var spec := VehicleCatalog.get_spec(id)
		var train := _train(id)
		var target := Drivetrain.reference_speed(spec)
		var grip := spec.grip * spec.mass * 9.81 * 0.55
		var seconds := train.sprint(target, grip)
		if absf(seconds - target / spec.acceleration) > 0.6:
			return false
	return true


func test_box_shifts_up_and_down_without_hunting() -> bool:
	var train := _train(&"marujo_travessia")
	var shifts := 0
	var highest := 1
	for i in 600:
		train.tick(1.0 / 60.0, 1.0, i * 0.08)
		shifts += 1 if train.shifted else 0
		highest = maxi(highest, train.gear)
	if highest != train.gear_speeds.size() or shifts > highest:
		return false
	for i in 600:
		train.tick(1.0 / 60.0, 0.0, maxf(48.0 - i * 0.1, 0.0))
	return train.gear == 1


func test_holding_a_speed_does_not_change_gear_forever() -> bool:
	var train := _train(&"marujo_pipa")
	for speed in range(4, 44):
		for i in 120:
			train.tick(1.0 / 60.0, 0.5, float(speed))
		var shifts := 0
		for i in 240:
			train.tick(1.0 / 60.0, 0.5, float(speed))
			shifts += 1 if train.shifted else 0
		if shifts > 0:
			return false
	return true


func test_reverse_pushes_backwards_and_is_slow() -> bool:
	var train := _train(&"marujo_pipa")
	train.gear = -1
	train.shift_left = 0.0
	var push := train.tick(1.0 / 60.0, 1.0, -1.0)
	var over := train.tick(1.0 / 60.0, 1.0, -30.0)
	return push < -100.0 and over == 0.0


func test_revs_stay_inside_the_dial() -> bool:
	var train := _train(&"quilha_rasante")
	for i in 900:
		train.tick(1.0 / 60.0, 1.0, minf(i * 0.12, 90.0), 5.0)
		if train.rpm < Drivetrain.IDLE_RPM - 1.0 or train.rpm > train.redline * 1.05:
			return false
	return true


func test_tyres_grip_less_when_wet_or_loose() -> bool:
	var dry := Tyre.ground_grip(&"asphalt", 0.0, &"tyre_sport")
	var wet := Tyre.ground_grip(&"asphalt", 1.0, &"tyre_sport")
	var sand := Tyre.ground_grip(&"sand", 0.0, &"tyre_sport")
	var knobbly := Tyre.ground_grip(&"sand", 0.0, &"tyre_offroad")
	return dry > wet and wet > sand and knobbly > sand * 1.4


func test_side_curve_peaks_then_slides() -> bool:
	var peak := Tyre.side_curve(0.13, 0.13)
	return (
		absf(peak - 1.0) < 0.01
		and Tyre.side_curve(0.05, 0.13) < peak
		and Tyre.side_curve(0.9, 0.13) < 0.9
		and Tyre.side_curve(0.9, 0.13) > 0.7
	)


func test_friction_circle_caps_the_sum() -> bool:
	var given := Tyre.share_grip(Vector2(3000.0, 4000.0), 2500.0)
	return absf(given.length() - 2500.0) < 0.5 and absf(given.angle() - 0.9273) < 0.001


func test_steering_lock_tightens_with_speed() -> bool:
	var slow := Tyre.steer_limit(2.0, 0.6, 2.6, 1.0, 0.13)
	var town := Tyre.steer_limit(14.0, 0.6, 2.6, 1.0, 0.13)
	var fast := Tyre.steer_limit(50.0, 0.6, 2.6, 1.0, 0.13)
	return slow == 0.6 and town < slow and fast < town and fast > 0.02
